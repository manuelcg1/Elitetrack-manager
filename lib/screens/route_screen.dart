import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:latlong2/latlong.dart';

import 'package:elite_track/excel.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/period.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/download_sheet.dart';
import 'package:elite_track/widgets/fleet_map.dart';
import 'package:elite_track/widgets/period_chooser.dart';

/// Recorrido histórico de un período, con reproducción y paradas.
class RouteScreen extends StatefulWidget {
  final Device device;
  const RouteScreen({super.key, required this.device});

  static const maxDays = 7;

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  /// x64 solo en varios días: a x16 una semana tardaría más de seis minutos.
  List<int> get _speeds => _period.days > 1 ? const [1, 4, 8, 16, 64] : const [1, 4, 8, 16];

  final _map = MapController();
  Period _period = Period.today();
  int _request = 0;
  List<Position> _route = [];
  List<(int, LatLng)> _drawn = [];
  List<Stop> _stops = [];
  bool _loading = true;
  String? _error;
  bool _mapReady = false;

  Timer? _timer;
  bool _playing = false;
  int _speedIndex = 2;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _pause();
    setState(() {
      _loading = true;
      _error = null;
    });
    final request = ++_request;
    bool active() => mounted && request == _request;
    final period = _period;
    try {
      final route = await loadRoute(widget.device.id, period, active);
      var stops = <Stop>[];
      if (active()) {
        try {
          stops = Fleet.instance.canStops
              ? await loadStops(widget.device.id, period, active)
              : computeStops(route);
        } catch (_) {
          stops = computeStops(route);
        }
      }
      if (!active()) return;
      setState(() {
        _route = route;
        _drawn = drawnPoints(route);
        _stops = stops;
        _index = route.isEmpty ? 0 : route.length - 1;
        _loading = false;
      });
      _fit();
    } on ApiException catch (e) {
      if (active()) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (active()) {
        setState(() {
          _error = 'No se pudo cargar el recorrido';
          _loading = false;
        });
      }
    }
  }

  void _fit() {
    if (!_mapReady || _route.isEmpty) return;
    fitPoints(_map, [for (final (_, p) in _drawn) p],
        padding: const EdgeInsets.fromLTRB(40, 130, 40, 400), maxZoom: 16);
  }

  void _toggle() => _playing ? _pause() : _play();

  void _play() {
    if (_route.length < 2) return;
    if (_index >= _route.length - 1) _index = 0;
    setState(() => _playing = true);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _pause() {
    _timer?.cancel();
    if (mounted && _playing) setState(() => _playing = false);
  }

  /// Avanza el reloj del recorrido: x1 = 10 s de recorrido por cada 0,1 s.
  void _tick() {
    final current = _route[_index].fixTime;
    if (current == null || _index >= _route.length - 1) {
      _pause();
      return;
    }
    final target = current.add(Duration(seconds: 10 * _speeds[_speedIndex]));
    var i = _index + 1;
    while (i < _route.length - 1 && !(_route[i].fixTime?.isAfter(target) ?? true)) {
      i++;
    }
    setState(() => _index = i);
    _map.move(latLngOf(_route[i]), _map.camera.zoom);
    if (i >= _route.length - 1) _pause();
  }

  @override
  Widget build(BuildContext context) {
    final points = [for (final (_, p) in _drawn) p];
    final current = _route.isEmpty ? null : _route[_index];
    final status = current == null
        ? VehicleStatus.stopped
        : current.speedKmh > 3
            ? VehicleStatus.moving
            : VehicleStatus.stopped;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: Fleet.instance.positions[widget.device.id] != null
                  ? latLngOf(Fleet.instance.positions[widget.device.id]!)
                  : defaultCenter,
              initialZoom: 13,
              maxZoom: mapMaxZoom,
              onMapReady: () => afterMapReady(() {
                if (!mounted) return;
                _mapReady = true;
                _fit();
              }),
            ),
            children: [
              brandTiles(),
              if (points.length > 1)
                PolylineLayer(polylines: [
                  Polyline(
                    points: points,
                    strokeWidth: 5,
                    color: Brand.green,
                    borderStrokeWidth: 2.5,
                    borderColor: Brand.greenDark,
                  ),
                  if (_index > 0)
                    Polyline(
                      points: [
                        for (final (i, p) in _drawn)
                          if (i < _index) p,
                        latLngOf(_route[_index]),
                      ],
                      strokeWidth: 5,
                      color: Brand.navy,
                      borderStrokeWidth: 1.5,
                      borderColor: Colors.white,
                    ),
                ]),
              MarkerLayer(markers: [
                for (final s in _stops) letterMarker(LatLng(s.latitude, s.longitude), 'P', Brand.amber),
                if (points.isNotEmpty) ...[
                  letterMarker(points.first, '', Brand.moving, size: 22),
                  letterMarker(points.last, '', Brand.navy, size: 22),
                ],
                if (current != null)
                  Marker(
                    point: latLngOf(current),
                    width: 52,
                    height: 52,
                    child: VehicleDot(status: status, course: current.course, size: 32),
                  ),
              ]),
            ],
          ),
          MapTopBar(title: 'Recorrido · ${widget.device.name}'),
          const TopMapCredit(),
          Align(alignment: Alignment.bottomCenter, child: _panel(current)),
          if (_loading) const Center(child: CircularProgressIndicator()),
        ]),
      ),
    );
  }

  Widget _panel(Position? current) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final start = _route.isEmpty ? null : _route.first.fixTime;
    final end = _route.isEmpty ? null : _route.last.fixTime;
    return BottomPanel(
      padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PeriodChooser(
          period: _period,
          maxDays: RouteScreen.maxDays,
          onChanged: (p) {
            setState(() {
              _period = p;
              _speedIndex = 2;
            });
            _load();
          },
        ),
        const SizedBox(height: 14),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Brand.redText, fontWeight: FontWeight.w600))
        else if (!_loading && _route.length < 2)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Sin recorrido en este período.',
                style: TextStyle(fontSize: 14, color: Brand.muted, fontWeight: FontWeight.w600)),
          )
        else ...[
          Row(children: [
            Material(
              color: Brand.green,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _route.length < 2 ? null : _toggle,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: BrandIcon(_playing ? BrandIcons.pause : BrandIcons.play,
                        size: 20, color: Brand.navy, stroke: 2.2),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 6,
                    activeTrackColor: Brand.greenMid,
                    inactiveTrackColor: Brand.divider,
                    thumbColor: Brand.navy,
                    overlayColor: Brand.green.withValues(alpha: .2),
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                  ),
                  child: Slider(
                    value: _index.toDouble(),
                    min: 0,
                    max: (_route.length - 1).clamp(1, 1 << 30).toDouble(),
                    onChanged: _route.length < 2
                        ? null
                        : (v) {
                            _pause();
                            setState(() => _index = v.round());
                            _map.move(latLngOf(_route[_index]), _map.camera.zoom);
                          },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    Text(start == null ? '' : _edge(start), style: _small),
                    Expanded(
                      child: current?.fixTime == null
                          ? const SizedBox()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                    '${_period.days > 1 ? dayTimeOf(current!.fixTime!) : timeOf(current!.fixTime!)}'
                                    ' · ${speedLabel(current.speedKmh)}',
                                    style: _small.copyWith(color: Brand.navy, fontWeight: FontWeight.w700)),
                              ),
                            ),
                    ),
                    Text(end == null ? '' : _edge(end), style: _small),
                  ]),
                ),
              ]),
            ),
            Material(
              color: Brand.soft,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _speedIndex = (_speedIndex + 1) % _speeds.length),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Text('x${_speeds[_speedIndex]}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: StatBox(
                  value: kmLabel(routeMeters(_route)),
                  label: 'Distancia',
                  background: Brand.bg,
                  size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatBox(
                  value: durationLabel(movingTime(_route)),
                  label: 'En movimiento',
                  background: Brand.bg,
                  size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StatBox(
                value: _stops.length == 1 ? '1 parada' : '${_stops.length} paradas',
                label: Fleet.instance.canStops ? 'Ver detalle' : 'Detenido',
                labelColor: Fleet.instance.canStops ? Brand.greenDark : Brand.muted,
                background: Brand.bg,
                size: 18,
                onTap: !Fleet.instance.canStops
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => StopsScreen(device: widget.device, period: _period))),
              ),
            ),
          ]),
          if (_route.length > 1 && !_loading) ...[
            const SizedBox(height: 12),
            DownloadButton(
              label: 'Descargar recorrido',
              report: 'Recorrido',
              device: widget.device.name,
              period: _period,
              contents: 'Incluye un resumen por día (distancia, tiempo en movimiento y paradas) '
                  'y el detalle con fecha, hora, velocidad y ubicación.',
              sheets: () => routeReport(widget.device.name, _period, _route, _stops),
            ),
          ],
        ],
      ]),
    );
  }

  String _edge(DateTime t) => _period.days > 1 ? DateFormat('d MMM', 'es').format(t) : timeOf(t);

  static const _small = TextStyle(fontSize: 12, color: Brand.muted);
}

/// Puntos de la línea con su índice en el recorrido. En recorridos largos omite
/// los que están a menos de 15 m del anterior (vehículo detenido).
List<(int, LatLng)> drawnPoints(List<Position> route) {
  const distance = Distance();
  final result = <(int, LatLng)>[];
  for (var i = 0; i < route.length; i++) {
    final p = latLngOf(route[i]);
    if (route.length > 2000 &&
        result.isNotEmpty &&
        i < route.length - 1 &&
        distance(result.last.$2, p) < 15) {
      continue;
    }
    result.add((i, p));
  }
  return result;
}
