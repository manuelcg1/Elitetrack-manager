import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/app_config.dart';

import 'package:elite_track/fleet.dart';
import 'package:elite_track/format.dart';
import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/alert_row.dart';
import 'package:elite_track/widgets/elite_logo.dart';
import 'package:elite_track/widgets/fleet_map.dart';

/// Inicio: resumen de la flota de hoy.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListenableBuilder(
        listenable: Fleet.instance,
        builder: (context, _) => _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final fleet = Fleet.instance;
    final user = TraccarApi.instance.user;
    final vehicles = user?.canSeeVehicles ?? false;
    final top = MediaQuery.of(context).padding.top;
    return RefreshIndicator(
      color: Brand.greenMid,
      onRefresh: fleet.refresh,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              Container(
                height: 160 + top,
                color: Brand.navy,
                padding: EdgeInsets.fromLTRB(22, top + 22, 22, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting(),
                            style: const TextStyle(fontSize: 14, color: Brand.onNavyMuted),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            vehicles ? 'Tu flota hoy' : 'Tus alertas hoy',
                            style: Brand.title(26, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    const EliteLogo(size: 44),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, top + 100, 16, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (vehicles) ...[_kpis(fleet), const SizedBox(height: 14)],
                    if (fleet.error != null && fleet.loaded) ...[
                      _errorBanner(fleet.error!),
                      const SizedBox(height: 14),
                    ],
                    _alertsCard(fleet),
                    if (vehicles) ...[const SizedBox(height: 14), _miniMap(fleet)],
                    if (!fleet.loaded) ...[
                      const SizedBox(height: 14),
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ] else if (fleet.todayAlerts.isEmpty) ...[
                      const SizedBox(height: 14),
                      const BrandCard(
                        radius: 14,
                        child: Row(
                          children: [
                            IconTile(
                              BrandIcons.shield,
                              color: Brand.greenDark,
                              background: Brand.movingTint,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Sin alertas hoy. Todo en orden.',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          for (final section in EliteTrackSections.all)
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 22), child: section),
        ],
      ),
    );
  }

  Widget _kpis(Fleet fleet) {
    final total = fleet.devices.length;
    final moving = fleet.count(VehicleStatus.moving) + fleet.count(VehicleStatus.alert);
    final offline = fleet.count(VehicleStatus.offline);
    String v(int n) => fleet.loaded ? '$n' : '–';
    return Row(
      children: [
        Expanded(
          child: StatBox(
            value: v(total),
            label: 'Vehículos',
            size: 28,
            shadow: true,
            onTap: () => HomeNav.go(HomeTab.vehiculos),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatBox(
            value: v(moving),
            label: 'En movimiento',
            size: 28,
            valueColor: Brand.greenDark,
            shadow: true,
            onTap: () {
              VehiclesScreen.filter.value = VehicleStatus.moving;
              HomeNav.go(HomeTab.vehiculos);
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: StatBox(
            value: v(offline),
            label: 'Conectando',
            size: 28,
            valueColor: Brand.muted,
            shadow: true,
            onTap: () {
              VehiclesScreen.filter.value = VehicleStatus.offline;
              HomeNav.go(HomeTab.vehiculos);
            },
          ),
        ),
      ],
    );
  }

  Widget _errorBanner(String text) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Brand.amberTint, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        const BrandIcon(BrandIcons.alert, size: 18, color: Brand.amberText),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: Brand.amberText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _alertsCard(Fleet fleet) {
    final groups = groupByType(fleet.todayAlerts);
    final total = fleet.todayAlerts.length;
    return BrandCard(
      shadow: true,
      onTap: () => HomeNav.go(HomeTab.alertas),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Alertas de hoy',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              const Text(
                'Ver todas',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Brand.greenDark),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                fleet.loaded ? '$total' : '–',
                style: Brand.title(40, color: total > 0 ? Brand.red : Brand.greenDark),
              ),
              const SizedBox(width: 14),
              Expanded(
                child:
                    total == 0
                        ? Text(
                          fleet.alertsFromPhone
                              ? 'Avisos recibidos en este teléfono'
                              : 'Sin alertas',
                          style: const TextStyle(fontSize: 13, color: Brand.muted),
                        )
                        : Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final g in groups.take(3))
                              BrandPill(
                                '${g.key} ${g.value.length}',
                                color: g.value.first.level.text,
                                background: g.value.first.level.tint,
                              ),
                          ],
                        ),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: Brand.divider),
            const SizedBox(height: 8),
            AlertRow(fleet.todayAlerts.first, flat: true),
          ],
        ],
      ),
    );
  }

  Widget _miniMap(Fleet fleet) {
    final markers = <Marker>[];
    for (final d in fleet.sortedDevices) {
      final p = fleet.positions[d.id];
      if (p == null || !p.hasLocation) continue;
      markers.add(
        vehicleMarker(device: d, position: p, status: fleet.statusOf(d), showLabel: false),
      );
    }
    final points = markers.map((m) => m.point).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 160,
        child: Stack(
          children: [
            IgnorePointer(
              child: FlutterMap(
                key: ValueKey(points.length),
                options: MapOptions(
                  initialCenter: points.isEmpty ? defaultCenter : points.first,
                  initialZoom: 11,
                  initialCameraFit:
                      points.length > 1
                          ? CameraFit.coordinates(
                            coordinates: points,
                            padding: const EdgeInsets.all(36),
                            maxZoom: 15,
                          )
                          : null,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [brandTiles(), MarkerLayer(markers: markers)],
              ),
            ),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: () => HomeNav.go(HomeTab.mapa)),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 12,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: Brand.navy,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: Brand.green, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Ver mapa en vivo',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Positioned(
                right: 6, bottom: 6, child: IgnorePointer(child: MapCredit(maxWidth: 170))),
          ],
        ),
      ),
    );
  }
}

/// Abre WhatsApp de EliteTrack con un mensaje ya escrito.
Future<void> openWhatsApp(String text) => launchUrl(
  Uri.parse('https://wa.me/${AppConfig.supportPhone}?text=${Uri.encodeComponent(text)}'),
  mode: LaunchMode.externalApplication,
);

/// Parte de Inicio que presenta a EliteTrack (contenido del brochure).
/// Cada sección es un hijo directo de la lista de Inicio: la lista solo
/// construye las que están en pantalla o cerca, y descarta las demás.
class EliteTrackSections {
  EliteTrackSections._();

  static final all = <Widget>[
    Builder(builder: (_) => _intro()),
    Builder(builder: (_) => _solutionsRail()),
    const WhyEliteTrack(),
    Builder(builder: (_) => _contactBanner()),
  ];

  static const _owlBg = Color(0xFFEBEBEB); // mismo gris que el fondo del GIF

  static const _solutions = [
    (BrandIcons.pin, 'Venta de GPS', 'Equipo propio, instalación, plataforma y capacitación.'),
    (BrandIcons.rent, 'Alquiler de GPS', 'Para proyectos temporales y menor inversión inicial.'),
    (BrandIcons.sim, 'Planes de datos', 'SIM, configuración y monitoreo del consumo 24 h.'),
    (
      BrandIcons.broadcast,
      'Retransmisión GPS',
      'Enviamos tu ubicación a clientes y centros de control.',
    ),
    (BrandIcons.plug, 'Integración de equipos', '¿Ya tienes GPS? Los integramos a la plataforma.'),
  ];

  static Widget _intro() => _owlBanner(
    kicker: 'ELITETRACK',
    title: 'Tu operación siempre conectada',
    text: 'Más que monitorear vehículos, protegemos tu operación.',
    button: 'Conoce más',
    buttonColor: Brand.navy,
    onTap: () => launchUrl(Uri.parse(AppConfig.companyWeb), mode: LaunchMode.externalApplication),
  );

  static Widget _solutionsRail() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text('Nuestras soluciones', style: Brand.title(19))),
          const Text('Desliza', style: TextStyle(fontSize: 12, color: Brand.muted)),
        ],
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 186,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: _solutions.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) => _solution(_solutions[i]),
        ),
      ),
    ],
  );

  static Widget _contactBanner() => _owlBanner(
    title: '¿Necesitas ampliar o mejorar tu flota?',
    text: 'Solicita una evaluación sin compromiso y diseñamos la solución para tu operación.',
    button: 'Escríbenos por WhatsApp',
    buttonIcon: BrandIcons.chat,
    buttonColor: Brand.greenDark,
    onTap: () => openWhatsApp('Hola EliteTrack, quiero una evaluación para mi flota.'),
  );

  static Widget _owlBanner({
    String? kicker,
    required String title,
    required String text,
    required String button,
    BrandIcons? buttonIcon,
    required Color buttonColor,
    required VoidCallback onTap,
  }) => Container(
    decoration: BoxDecoration(color: _owlBg, borderRadius: BorderRadius.circular(22)),
    clipBehavior: Clip.antiAlias,
    padding: const EdgeInsets.only(left: 16, top: 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (kicker != null) ...[
                  Text(
                    kicker,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .9,
                      color: Brand.greenDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(title, style: Brand.title(17)),
                const SizedBox(height: 8),
                Text(
                  text,
                  style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF3E4D5C)),
                ),
                const SizedBox(height: 12),
                Material(
                  color: buttonColor,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (buttonIcon != null) ...[
                            BrandIcon(buttonIcon, size: 16, color: Colors.white),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              button,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        const _Owl(height: 150),
      ],
    ),
  );

  static Widget _solution((BrandIcons, String, String) s) => SizedBox(
    width: 168,
    child: Material(
      color: Brand.navy,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => openWhatsApp('Hola EliteTrack, quiero información sobre ${s.$2}.'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF163450),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: BrandIcon(s.$1, size: 20, color: Brand.green),
              ),
              const SizedBox(height: 10),
              Text(
                s.$2,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Text(
                  s.$3,
                  style: const TextStyle(color: Color(0xFFC3D0DD), fontSize: 12, height: 1.4),
                ),
              ),
              const Text(
                'Consultar',
                style: TextStyle(color: Brand.green, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// "¿Por qué elegir EliteTrack?": cada motivo se abre al tocarlo y muestra su
/// información. Solo uno queda abierto a la vez.
class WhyEliteTrack extends StatefulWidget {
  const WhyEliteTrack({super.key});

  static const reasons = [
    (BrandIcons.pulse, 'Tiempo real', 'Todas tus unidades a la vista.'),
    (BrandIcons.monitor, 'Plataforma 24/7', 'Desde la computadora o el celular.'),
    (BrandIcons.shield, 'Información confiable', 'Historial, recorridos, velocidad y eventos.'),
    (BrandIcons.plug, 'Integración GPS', 'Integramos tus equipos propios.'),
    (BrandIcons.headset, 'Soporte especializado', 'Atención personalizada y rápida.'),
    (BrandIcons.bars, 'Escalabilidad', 'Para flotas pequeñas, medianas y grandes.'),
  ];

  @override
  State<WhyEliteTrack> createState() => _WhyEliteTrackState();
}

class _WhyEliteTrackState extends State<WhyEliteTrack> {
  int? _open;

  @override
  Widget build(BuildContext context) => BrandCard(
    radius: 22,
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('¿Por qué elegir EliteTrack?', style: Brand.title(19)),
        const SizedBox(height: 8),
        for (final (i, r) in WhyEliteTrack.reasons.indexed) ...[
          if (i > 0) const Divider(height: 1, color: Brand.divider),
          _item(i, r),
        ],
      ],
    ),
  );

  Widget _item(int i, (BrandIcons, String, String) r) {
    final open = _open == i;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _open = open ? null : i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconTile(r.$1, color: Brand.greenDark, background: Brand.greenTint),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      r.$2,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? -.25 : .25,
                    duration: const Duration(milliseconds: 180),
                    child: const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child:
                    open
                        ? Padding(
                          padding: const EdgeInsets.only(left: 48, top: 6),
                          child: Text(
                            r.$3,
                            style: const TextStyle(fontSize: 14, height: 1.4, color: Brand.muted),
                          ),
                        )
                        : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Búho animado. Se decodifica al tamaño que se muestra (no a 314 px) para
/// usar poca memoria; la lista lo descarta (y deja de animarse) al salir de pantalla.
class _Owl extends StatelessWidget {
  final double height;
  const _Owl({required this.height});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.of(context).devicePixelRatio;
    // Bordes del GIF difuminados para que se funda con el fondo del banner.
    return RepaintBoundary(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback:
            (rect) => const LinearGradient(
              colors: [Colors.transparent, Colors.black],
              stops: [0, .22],
            ).createShader(rect),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black],
                stops: [0, .18],
              ).createShader(rect),
          child: Image.asset(
            'assets/brand/buho.gif',
            height: height,
            cacheHeight: (height * dpr).round().clamp(1, 300),
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}
