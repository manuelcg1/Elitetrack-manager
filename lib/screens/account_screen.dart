import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/login_screen.dart';
import 'package:elite_track/traccar_api.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('Dejarás de recibir alertas en este teléfono.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirmed != true) return;
    await PushService.instance.unregisterForUser();
    await TraccarApi.instance.logout();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = TraccarApi.instance.user;
    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.account_circle, size: 40),
          title: Text(user?.name ?? ''),
          subtitle: Text(user?.email ?? ''),
        ),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Perfil'),
          subtitle: Text(user?.administrator == true
              ? 'Administrador'
              : (user?.canAdminister ?? false)
                  ? 'Con acceso a administración'
                  : 'Cliente'),
        ),
        ListTile(
          leading: const Icon(Icons.dns_outlined),
          title: const Text('Servidor'),
          subtitle: Text(AppConfig.serverUri.toString()),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Copiar token de notificaciones'),
          subtitle: const Text('Para pruebas en el servidor de ensayo'),
          onTap: () async {
            final token = await FirebaseMessaging.instance.getToken();
            if (token == null) {
              showMessage('Aún no hay token de notificaciones');
              return;
            }
            await Clipboard.setData(ClipboardData(text: token));
            showMessage('Token copiado');
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Cerrar sesión'),
          onTap: () => _logout(context),
        ),
        AboutListTile(
          icon: const Icon(Icons.info_outline),
          applicationName: AppConfig.name,
          applicationLegalese:
              'Basada en Traccar Manager (Apache License 2.0).\n'
              'Copyright Anton Tananaev y colaboradores.',
          child: const Text('Acerca de y licencias'),
        ),
      ],
    );
  }
}
