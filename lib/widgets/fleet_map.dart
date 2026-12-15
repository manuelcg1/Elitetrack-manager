import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/models.dart';
import 'package:elite_track/theme/brand.dart';

/// Centro por defecto (Lima) cuando aún no hay posiciones.
const defaultCenter = LatLng(-12.0464, -77.0428);

/// Acercamiento máximo: más allá no hay cartografía y el mapa quedaría vacío.
const mapMaxZoom = 19.0;

/// Ejecuta [action] cuando el mapa terminó de abrirse. Mover la cámara dentro de
/// onMapReady deja el mapa sin cartografía: flutter_map avisa después su tamaño
/// con la cámara anterior y descarta las teselas recién pedidas.
void afterMapReady(VoidCallback action) => Future<void>(action);

LatLng latLngOf(Position p) => LatLng(p.latitude, p.longitude);

/// Vista del mapa base elegida por el usuario (se recuerda en el teléfono).
class MapStyle {
  MapStyle._();
  static const _key = 'map_satellite';
  static final hybrid = ValueNotifier<bool>(false);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    hybrid.value = AppConfig.hybridEnabled && (prefs.getBool(_key) ?? false);
  }

  static Future<void> toggle() async {
    hybrid.value = !hybrid.value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, hybrid.value);
  }
}

/// Mapa base: calles (OpenStreetMap) o híbrido (satélite con calles y nombres).
Widget brandTiles() => ValueListenableBuilder<bool>(
      valueListenable: MapStyle.hybrid,
      builder: (context, hybrid, _) => hybrid
          ? Stack(children: hybridLayers())
          : TileLayer(
              key: const ValueKey('osm'),
              urlTemplate: AppConfig.mapTiles,
              userAgentPackageName: 'site.elitetrack.app',
              maxZoom: mapMaxZoom,
            ),
    );

/// Capas del mapa híbrido. En zonas rurales Esri no tiene imagen más allá del
/// nivel 17: la capa de base amplía esa imagen y la de detalle se pone encima
/// solo donde existe, para que el mapa nunca quede vacío al acercarse.
@visibleForTesting
List<TileLayer> hybridLayers() {
  const options = {'token': AppConfig.esriKey};
  TileProvider provider({bool silent = false}) => NetworkTileProvider(
        headers: {'Referer': AppConfig.esriReferrer},
        silenceExceptions: silent,
      );
  return [
    TileLayer(
      key: const ValueKey('hybrid-base'),
      urlTemplate: AppConfig.hybridImagery,
      additionalOptions: options,
      tileProvider: provider(),
      userAgentPackageName: 'site.elitetrack.app',
      maxNativeZoom: 17,
      maxZoom: mapMaxZoom,
    ),
    TileLayer(
      key: const ValueKey('hybrid-detail'),
      urlTemplate: AppConfig.hybridImagery,
      additionalOptions: options,
      tileProvider: provider(silent: true),
      userAgentPackageName: 'site.elitetrack.app',
      minZoom: 18,
      maxZoom: mapMaxZoom,
    ),
    TileLayer(
      key: const ValueKey('hybrid-labels'),
      urlTemplate: AppConfig.hybridLabels,
      additionalOptions: options,
      tileProvider: provider(),
      userAgentPackageName: 'site.elitetrack.app',
      tileDimension: 512,
      zoomOffset: -1,
      minZoom: 1,
      maxZoom: mapMaxZoom,
    ),
  ];
}

/// Crédito del mapa base (obligatorio para OpenStreetMap y Esri).
class MapCredit extends StatelessWidget {
  final double maxWidth;
  const MapCredit({super.key, this.maxWidth = 250});

  void _open(BuildContext context, bool hybrid) {
    if (!hybrid) {
      launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'),
          mode: LaunchMode.externalApplication);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Powered by Esri'),
        content: const Text(AppConfig.hybridSources),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: MapStyle.hybrid,
        builder: (context, hybrid, _) => GestureDetector(
          onTap: () => _open(context, hybrid),
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .85),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(hybrid ? AppConfig.hybridAttribution : AppConfig.mapAttribution,
                style: TextStyle(fontSize: hybrid ? 8.5 : 10, color: Brand.muted)),
          ),
        ),
      );
}

/// Botón para cambiar entre mapa de calles e híbrido.
class HybridButton extends StatelessWidget {
  final double size;
  const HybridButton({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: MapStyle.hybrid,
        builder: (context, hybrid, _) => Tooltip(
          message: hybrid ? 'Ver mapa de calles' : 'Ver mapa híbrido',
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: Brand.shadow(.15)),
            child: Material(
              color: hybrid ? Brand.navy : Colors.white,
              shape: hybrid
                  ? const CircleBorder(side: BorderSide(color: Brand.green, width: 2))
                  : const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: MapStyle.toggle,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Center(
                      child: BrandIcon(BrandIcons.globe,
                          size: 20, color: hybrid ? Brand.green : Brand.navy)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Crédito ubicado arriba a la derecha, debajo de la barra superior.
class TopMapCredit extends StatelessWidget {
  final double offset;
  const TopMapCredit({super.key, this.offset = 60});

  @override
  Widget build(BuildContext context) => Positioned(
        right: 10,
        top: MediaQuery.of(context).padding.top + offset,
        child: const MapCredit(),
      );
}

/// Encuadra el mapa para que entren todos los puntos.
void fitPoints(MapController controller, List<LatLng> points,
    {EdgeInsets padding = const EdgeInsets.all(60), double maxZoom = 16}) {
  if (points.isEmpty) return;
  if (points.length == 1) {
    controller.move(points.first, maxZoom);
    return;
  }
  controller.fitCamera(CameraFit.coordinates(
    coordinates: points,
    padding: padding,
    maxZoom: maxZoom,
  ));
}

/// Marcador de vehículo con el color de su estado. Si está en movimiento
/// muestra la flecha hacia su rumbo; con alerta, un halo rojo que late.
class VehicleDot extends StatefulWidget {
  final VehicleStatus status;
  final double course;
  final double size;

  const VehicleDot({super.key, required this.status, this.course = 0, this.size = 30});

  @override
  State<VehicleDot> createState() => _VehicleDotState();
}

class _VehicleDotState extends State<VehicleDot> with SingleTickerProviderStateMixin {
  AnimationController? _pulse;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(VehicleDot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.status == VehicleStatus.alert && _pulse == null) {
      _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
        ..repeat();
    } else if (widget.status != VehicleStatus.alert && _pulse != null) {
      _pulse!.dispose();
      _pulse = null;
    }
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  Widget _inner() {
    final s = widget.size;
    switch (widget.status) {
      case VehicleStatus.moving:
      case VehicleStatus.alert:
        return Transform.rotate(
          angle: widget.course * math.pi / 180,
          child: _NavArrow(size: s * .5),
        );
      case VehicleStatus.stopped:
        return Text('P',
            style: TextStyle(
                color: Colors.white, fontSize: s * .4, fontWeight: FontWeight.w700, height: 1));
      case VehicleStatus.offline:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final dot = Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        color: widget.status.color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      alignment: Alignment.center,
      child: _inner(),
    );
    final pulse = _pulse;
    if (pulse == null) return dot;
    return SizedBox(
      width: s * 1.6,
      height: s * 1.6,
      child: Stack(alignment: Alignment.center, children: [
        AnimatedBuilder(
          animation: pulse,
          builder: (_, _) => Transform.scale(
            scale: .6 + pulse.value * 1.2,
            child: Opacity(
              opacity: (1 - pulse.value) * .6,
              child: Container(
                width: s,
                height: s,
                decoration: const BoxDecoration(color: Brand.red, shape: BoxShape.circle),
              ),
            ),
          ),
        ),
        dot,
      ]),
    );
  }
}

class _NavArrow extends StatelessWidget {
  final double size;
  const _NavArrow({required this.size});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ArrowPainter());
}

class _ArrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 24;
    final path = Path()
      ..moveTo(12 * w, 3 * w)
      ..lineTo(19 * w, 20 * w)
      ..lineTo(12 * w, 16 * w)
      ..lineTo(5 * w, 20 * w)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Marcador completo para el mapa: punto más etiqueta con el nombre.
Marker vehicleMarker({
  required Device device,
  required Position position,
  required VehicleStatus status,
  bool selected = false,
  bool showLabel = true,
  VoidCallback? onTap,
}) {
  final size = selected ? 36.0 : 30.0;
  return Marker(
    point: latLngOf(position),
    width: 150,
    height: 96,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          VehicleDot(status: status, course: position.course, size: size),
          if (showLabel || selected)
            Positioned(
              top: 48 + size / 2 + 2,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 140),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: selected ? Brand.navy : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 6)],
                ),
                child: Text(
                  device.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : Brand.navy,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Punto redondo con letra (inicio, fin, paradas "P").
Marker letterMarker(LatLng point, String letter, Color color, {double size = 24}) => Marker(
      point: point,
      width: size,
      height: size,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
        ),
        alignment: Alignment.center,
        child: Text(letter,
            style: const TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, height: 1)),
      ),
    );

/// Barra superior sobre el mapa: botón volver y título en píldora blanca.
class MapTopBar extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const MapTopBar({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: [
            MapButton(
              icon: BrandIcons.chevronLeft,
              tooltip: 'Volver',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: Brand.shadow(.15),
                ),
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ]),
        ),
      );
}

/// Hoja blanca inferior con la manija gris, como en el prototipo.
class BottomPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const BottomPanel(
      {super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 10, 20, 18)});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
                color: Brand.navy.withValues(alpha: .12),
                blurRadius: 24,
                offset: const Offset(0, -8)),
          ],
        ),
        padding: padding,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Brand.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          child,
        ]),
      );
}

/// Botón de acción del panel (oscuro o suave).
class PanelButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final BrandIcons? icon;
  const PanelButton(
      {super.key, required this.label, required this.onTap, this.primary = false, this.icon});

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : Brand.navy;
    return Material(
      color: primary ? Brand.navy : Brand.soft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 46,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[
              BrandIcon(icon!, size: 17, color: primary ? Brand.green : Brand.navy, stroke: 2),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg)),
            ),
          ]),
        ),
      ),
    );
  }
}
