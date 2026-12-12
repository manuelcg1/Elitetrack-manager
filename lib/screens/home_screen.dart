import 'dart:async';

import 'package:flutter/material.dart';

import 'package:elite_track/main.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/account_screen.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/screens/web_screen.dart';
import 'package:elite_track/traccar_api.dart';

class _Section {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() builder;
  _Section(this.label, this.icon, this.selectedIcon, this.builder);
}

/// Pantalla principal. Las secciones dependen del perfil del usuario
/// (administrator y menuKeys de /api/session), igual que el menú de la web.
/// La app solo oculta opciones: los permisos reales los impone el servidor.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  late final List<_Section> _sections;
  final _built = <int, Widget>{};
  StreamSubscription<int>? _openSubscription;

  @override
  void initState() {
    super.initState();
    final user = TraccarApi.instance.user!;
    _sections = [
      _Section('Alertas', Icons.notifications_outlined, Icons.notifications,
          () => const AlertsScreen()),
      if (user.canSeeVehicles)
        _Section('Vehículos', Icons.directions_car_outlined, Icons.directions_car,
            () => const VehiclesScreen()),
      if (user.canAdminister)
        _Section('Administración', Icons.admin_panel_settings_outlined,
            Icons.admin_panel_settings, () => const WebScreen(embedded: true)),
      _Section('Cuenta', Icons.person_outline, Icons.person,
          () => const AccountScreen()),
    ];
    _openSubscription = PushService.instance.openEvent.stream.listen(_openEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pending = PushService.instance.takePendingEvent();
      if (pending != null) _openEvent(pending);
      final error = await PushService.instance.registerForUser();
      if (error != null) showMessage(error);
    });
  }

  @override
  void dispose() {
    _openSubscription?.cancel();
    super.dispose();
  }

  void _openEvent(int eventId) {
    navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => WebScreen(path: 'event/$eventId', title: 'Ubicación de la alerta'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    _built.putIfAbsent(_index, () => _sections[_index].builder());
    final isWeb = _sections[_index].label == 'Administración';
    return Scaffold(
      appBar: isWeb ? null : AppBar(title: Text(_sections[_index].label)),
      body: SafeArea(
        top: isWeb,
        child: IndexedStack(
          index: _index,
          children: [
            for (var i = 0; i < _sections.length; i++)
              _built[i] ?? const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final s in _sections)
            NavigationDestination(
              icon: Icon(s.icon),
              selectedIcon: Icon(s.selectedIcon),
              label: s.label,
            ),
        ],
      ),
    );
  }
}
