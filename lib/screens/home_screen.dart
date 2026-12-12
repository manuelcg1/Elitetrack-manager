import 'dart:async';

import 'package:flutter/material.dart';

import 'package:elite_track/event_navigation.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/dashboard_screen.dart';
import 'package:elite_track/screens/live_map_screen.dart';
import 'package:elite_track/screens/more_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';

enum HomeTab { inicio, mapa, vehiculos, alertas, mas }

/// Navegación entre pestañas desde cualquier pantalla (por ejemplo,
/// "Ver mapa en vivo" en Inicio o "Seguir en vivo" en el detalle).
class HomeNav {
  HomeNav._();
  static final tab = ValueNotifier<HomeTab>(HomeTab.inicio);

  /// Vehículo a seleccionar en el mapa.
  static final focusDevice = ValueNotifier<int?>(null);

  static void go(HomeTab t) => tab.value = t;

  static void followOnMap(BuildContext context, int deviceId) {
    focusDevice.value = deviceId;
    tab.value = HomeTab.mapa;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class _Section {
  final HomeTab tab;
  final String label;
  final BrandIcons icon;
  final Widget Function() builder;
  _Section(this.tab, this.label, this.icon, this.builder);
}

/// Pantalla principal con las 5 pestañas del prototipo. Las que muestran
/// vehículos dependen del perfil (menuKeys de /api/session), igual que el menú
/// de la web; los permisos reales los impone el servidor.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final List<_Section> _sections;
  final _built = <HomeTab, Widget>{};
  StreamSubscription<int>? _openSubscription;

  @override
  void initState() {
    super.initState();
    final user = TraccarApi.instance.user!;
    _sections = [
      _Section(HomeTab.inicio, 'Inicio', BrandIcons.home, () => const DashboardScreen()),
      if (user.canSeeVehicles) ...[
        _Section(HomeTab.mapa, 'Mapa', BrandIcons.map, () => const LiveMapScreen()),
        _Section(HomeTab.vehiculos, 'Vehículos', BrandIcons.truck, () => const VehiclesScreen()),
      ],
      _Section(HomeTab.alertas, 'Alertas', BrandIcons.bell, () => const AlertsScreen()),
      _Section(HomeTab.mas, 'Más', BrandIcons.grid, () => const MoreScreen()),
    ];
    HomeNav.tab.value = HomeTab.inicio;
    HomeNav.tab.addListener(_changed);
    Fleet.instance.addListener(_changed);
    Fleet.instance.start();
    _openSubscription = PushService.instance.openEvent.stream.listen(openEventLocation);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pending = PushService.instance.takePendingEvent();
      if (pending != null) openEventLocation(pending);
      final error = await PushService.instance.registerForUser();
      if (error != null) showMessage(error);
    });
  }

  @override
  void dispose() {
    HomeNav.tab.removeListener(_changed);
    Fleet.instance.removeListener(_changed);
    _openSubscription?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  int get _index {
    final i = _sections.indexWhere((s) => s.tab == HomeNav.tab.value);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    _built.putIfAbsent(_sections[index].tab, () => _sections[index].builder());
    final badge = Fleet.instance.todayAlerts.length;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) HomeNav.go(HomeTab.inicio);
      },
      child: Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            for (final s in _sections) _built[s.tab] ?? const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: _BottomBar(
          sections: _sections,
          index: index,
          badge: badge,
          onTap: (i) => HomeNav.go(_sections[i].tab),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final List<_Section> sections;
  final int index;
  final int badge;
  final ValueChanged<int> onTap;

  const _BottomBar(
      {required this.sections, required this.index, required this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Brand.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(children: [
            for (var i = 0; i < sections.length; i++)
              Expanded(child: _item(sections[i], i == index, () => onTap(i))),
          ]),
        ),
      ),
    );
  }

  Widget _item(_Section s, bool active, VoidCallback tap) {
    final color = active ? Brand.navy : Brand.muted;
    final showBadge = s.tab == HomeTab.alertas && badge > 0;
    return Semantics(
      selected: active,
      button: true,
      label: s.label,
      child: InkResponse(
        onTap: tap,
        radius: 36,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 32,
              decoration: BoxDecoration(
                color: active ? Brand.greenTint : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: BrandIcon(s.icon, size: 22, color: color),
            ),
            if (showBadge)
              Positioned(
                left: 34,
                top: -4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: Brand.badge,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(badge > 99 ? '99+' : '$badge',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700, height: 1)),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          Text(s.label,
              style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }
}
