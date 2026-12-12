import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/screens/vehicle_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/day_chooser.dart';
import 'package:elite_track/widgets/fleet_map.dart';

/// Recorrido histórico de un día, con reproducción y paradas.
class RouteScreen extends StatefulWidget {
  final Device device;
  final DateTime? day;
  const RouteScreen({super.key, required this.device, this.day});

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  static const _speeds = [1, 4, 8, 16];

  final _map = MapController();
  late DateTime _day = widget.day ?? DateTime.now();
  List<Position> _route = [];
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
    final (from, to) = dayRange(_day);
    final api = TraccarApi.instance;
    try {
      final route = (await api.route(widget.device.id, from, to)).where((p) => p.valid).toList();
      var stops = <Stop>[];
      if (Fleet.instance.canReports) {
        try {
          stops = await api.stops(widget.device.id, from, to);
        } catch (_) {
          stops = computeStops(route);
        }
      } else {
        stops = computeStops(route);
      }
      if (!mounted) return;
      setState(() {
        _route = route;
        _stops = stops;
        _index = route.isEmpty ? 0 : route.length - 1;
        _loading = false;
      });
      _fit();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'No se pudo cargar el recorrido';
          _loading = false;
        });
      }
    }
  }

  void _fit() {
    if (!_mapReady || _route.isEmpty) return;
    fitPoints(_map, _route.map(latLngOf).toList(),
        padding: const EdgeInsets.fromLTRB(40, 130, 40, 330), maxZoom: 16);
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
    final points = _route.map(latLngOf).toList();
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
              onMapReady: () {
                _mapReady = true;
                _fit();
              },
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
                      points: points.sublist(0, _index + 1),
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
        DayChooser(
          day: _day,
          onChanged: (d) {
            setState(() => _day = d);
            _load();
          },
        ),
        const SizedBox(height: 14),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Brand.redText, fontWeight: FontWeight.w600))
        else if (!_loading && _route.length < 2)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Sin recorrido este día.',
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
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    Text(start == null ? '' : timeOf(start), style: _small),
                    const Spacer(),
                    if (current?.fixTime != null)
                      Text('${timeOf(current!.fixTime!)} · ${speedLabel(current.speedKmh)}',
                          style: _small.copyWith(color: Brand.navy, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(end == null ? '' : timeOf(end), style: _small),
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
                label: 'Ver detalle',
                labelColor: Brand.greenDark,
                background: Brand.bg,
                size: 18,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => StopsScreen(device: widget.device, day: _day))),
              ),
            ),
          ]),
        ],
      ]),
    );
  }

  static const _small = TextStyle(fontSize: 12, color: Brand.muted);
}
