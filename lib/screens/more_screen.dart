import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/fleet.dart';
import 'package:elite_track/main.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/documents.dart';
import 'package:elite_track/screens/alerts_screen.dart';
import 'package:elite_track/screens/documents_screen.dart';
import 'package:elite_track/screens/login_screen.dart';
import 'package:elite_track/screens/manual_screen.dart';
import 'package:elite_track/screens/route_screen.dart';
import 'package:elite_track/screens/stops_screen.dart';
import 'package:elite_track/screens/vehicles_screen.dart';
import 'package:elite_track/screens/web_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/elite_logo.dart';

/// "Más": perfil, reportes, notificaciones, administración y cierre de sesión.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('Dejarás de recibir alertas en este teléfono.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar', style: TextStyle(color: Brand.muted))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (confirmed != true) return;
    await PushService.instance.unregisterForUser();
    Fleet.instance.stop();
    DocumentsStore.instance.clear();
    await TraccarApi.instance.logout();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final user = TraccarApi.instance.user;
    final vehicles = user?.canSeeVehicles ?? false;
    final role = user?.administrator == true ? 'Administrador' : 'Cliente';
    final initials = (user?.name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return Scaffold(
      appBar: AppBar(title: const Text('Más')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          BrandCard(
            color: Brand.navy,
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Brand.green, width: 2),
                  color: Brand.navy2,
                ),
                alignment: Alignment.center,
                child: Text(initials.isEmpty ? 'ET' : initials,
                    style: Brand.title(18, color: Colors.white)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Brand.title(18, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Brand.onNavyMuted)),
                ]),
              ),
              BrandPill(role, color: Brand.navy, background: Brand.green),
            ]),
          ),
          if (vehicles) ...[
            _group('REPORTES'),
            _menu([
              if (Fleet.instance.canStops)
                _Item(BrandIcons.parking, 'Paradas', 'Dónde y cuánto se detuvo cada vehículo',
                    () => _push(context, const StopsScreen())),
              if (Fleet.instance.canRoute)
                _Item(BrandIcons.route, 'Recorridos', 'Ruta de las fechas que elijas, con reproducción',
                    () async {
                  final d = await pickDevice(context);
                  if (d != null && context.mounted) _push(context, RouteScreen(device: d));
                }),
              _Item(BrandIcons.bell, 'Alertas por vehículo', 'Cuántas alertas tuvo cada unidad',
                  () => _push(context, const AlertsScreen())),
            ]),
          ],
          if (Fleet.instance.canDocuments) ...[
            _group('GESTIÓN'),
            _menu([
              _Item(BrandIcons.book, 'Documentos', 'Vencimientos de tus vehículos',
                  () => _push(context, const DocumentsScreen()),
                  trailing: const _DocsBadge()),
            ]),
          ],
          _group('CUENTA'),
          _menu([
            _Item(BrandIcons.sound, 'Notificaciones y sonido', 'Prueba el sonido de las alertas',
                () => _push(context, const NotificationsScreen())),
            if (user?.canAdminister ?? false)
              _Item(BrandIcons.settings, 'Administración', 'Usuarios, geocercas y configuración',
                  () => _push(context, const WebScreen(title: 'Administración')),
                  tag: 'Según permiso'),
            _Item(BrandIcons.help, 'Ayuda y soporte', 'WhatsApp, llamada, correo y web',
                () => _push(context, const SupportScreen())),
            _Item(BrandIcons.info, 'Acerca de', 'Versión y licencias', () {
              showAboutDialog(
                context: context,
                applicationName: AppConfig.name,
                applicationVersion: AppConfig.version,
                applicationIcon: const EliteLogo(size: 48),
                applicationLegalese: 'Basada en Traccar Manager (Apache License 2.0).\n'
                    'Copyright Anton Tananaev y colaboradores.\n'
                    'Mapas © colaboradores de OpenStreetMap.',
              );
            }),
          ]),
          const SizedBox(height: 18),
          BrandCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => _logout(context),
            child: const Row(children: [
              IconTile(BrandIcons.logout, color: Brand.red, background: Brand.redTint),
              SizedBox(width: 12),
              Text('Cerrar sesión',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Brand.red)),
            ]),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text('${AppConfig.name} ${AppConfig.version} · ${TraccarApi.instance.baseUri.host}',
                style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ),
        ],
      ),
    );
  }

  Widget _group(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: Brand.muted, letterSpacing: .8)),
      );

  Widget _menu(List<_Item> items) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 64, color: Brand.divider),
            _tile(items[i]),
          ],
        ]),
      );

  Widget _tile(_Item item) => Material(
        color: Colors.white,
        child: InkWell(
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              IconTile(item.icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(item.subtitle,
                      style: const TextStyle(fontSize: 12, color: Brand.muted)),
                ]),
              ),
              if (item.trailing != null) ...[
                item.trailing!,
                const SizedBox(width: 6),
              ],
              if (item.tag != null) ...[
                BrandPill(item.tag!, color: Brand.greenDark, background: Brand.movingTint),
                const SizedBox(width: 6),
              ],
              const BrandIcon(BrandIcons.chevronRight, size: 18, color: Brand.muted),
            ]),
          ),
        ),
      );
}

class _Item {
  final BrandIcons icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? tag;
  final Widget? trailing;
  _Item(this.icon, this.title, this.subtitle, this.onTap, {this.tag, this.trailing});
}

/// Cuántos documentos están vencidos o por vencer.
class _DocsBadge extends StatelessWidget {
  const _DocsBadge();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<VehicleDoc>>(
        future: DocumentsStore.instance.load(),
        builder: (context, snap) {
          final n = snap.hasData ? DocumentsStore.needingAttention(snap.data!) : 0;
          if (n == 0) return const SizedBox.shrink();
          return BrandPill('$n por atender', color: Brand.redText, background: Brand.redTint);
        },
      );
}

/// Estado de las notificaciones, prueba del sonido y token para soporte.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final allowed = await PushService.instance.notificationsAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  @override
  Widget build(BuildContext context) {
    final allowed = _allowed;
    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          BrandCard(
            child: Row(children: [
              IconTile(allowed == false ? BrandIcons.alert : BrandIcons.bell,
                  size: 44,
                  color: allowed == false ? Brand.red : Brand.greenDark,
                  background: allowed == false ? Brand.redTint : Brand.movingTint),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    allowed == null
                        ? 'Revisando…'
                        : allowed
                            ? 'Alertas activadas'
                            : 'Alertas desactivadas',
                    style: Brand.title(17),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    allowed == false
                        ? 'Actívalas en los ajustes del teléfono para recibir las alarmas.'
                        : 'Recibirás las alarmas de tus vehículos con el sonido de EliteTrack.',
                    style: const TextStyle(fontSize: 13, color: Brand.muted, height: 1.35),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: () async {
                await PushService.instance.testSound();
                _check();
              },
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                BrandIcon(BrandIcons.sound, size: 18, color: Brand.green, stroke: 2.2),
                SizedBox(width: 8),
                Text('Probar sonido de alerta'),
              ]),
            ),
          ),
          const SizedBox(height: 22),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('SOPORTE',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: Brand.muted, letterSpacing: .8)),
          ),
          const SizedBox(height: 8),
          BrandCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () async {
              final token = await FirebaseMessaging.instance.getToken();
              if (token == null) {
                showMessage('Aún no hay token de notificaciones');
                return;
              }
              await Clipboard.setData(ClipboardData(text: token));
              showMessage('Token copiado');
            },
            child: const Row(children: [
              IconTile(BrandIcons.key),
              SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Copiar token de notificaciones',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('Solo si soporte te lo pide',
                      style: TextStyle(fontSize: 12, color: Brand.muted)),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Ayuda y soporte: canales de contacto de EliteTrack.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) showMessage('No se encontró una app para abrir este contacto');
  }

  @override
  Widget build(BuildContext context) {
    final user = TraccarApi.instance.user;
    final hello = Uri.encodeComponent(
        'Hola EliteTrack, necesito ayuda con la app.${user == null ? '' : ' Usuario: ${user.email}'}');
    return Scaffold(
      appBar: AppBar(title: const Text('Ayuda y soporte')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          BrandCard(
            color: Brand.navy,
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              const EliteLogo(size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('¿Cómo te ayudamos?', style: Brand.title(19, color: Colors.white)),
                  const SizedBox(height: 4),
                  const Text('Escríbenos o llámanos y el equipo de EliteTrack te atiende.',
                      style: TextStyle(fontSize: 13, color: Brand.onNavyMuted, height: 1.35)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          _contact(
            icon: BrandIcons.chat,
            title: 'WhatsApp',
            value: AppConfig.supportPhoneLabel,
            color: Brand.greenDark,
            tint: Brand.movingTint,
            highlight: true,
            onTap: () => _open(Uri.parse('https://wa.me/${AppConfig.supportPhone}?text=$hello')),
          ),
          const SizedBox(height: 10),
          _contact(
            icon: BrandIcons.phone,
            title: 'Llamar',
            value: AppConfig.supportPhoneLabel,
            onTap: () => _open(Uri.parse('tel:+${AppConfig.supportPhone}')),
          ),
          const SizedBox(height: 10),
          _contact(
            icon: BrandIcons.mail,
            title: 'Correo',
            value: AppConfig.supportEmail,
            onTap: () => _open(Uri(
              scheme: 'mailto',
              path: AppConfig.supportEmail,
              query: 'subject=${Uri.encodeComponent('Soporte app EliteTrack')}',
            )),
          ),
          const SizedBox(height: 10),
          _contact(
            icon: BrandIcons.book,
            title: 'Manual de usuario',
            value: 'Cómo usar la app, paso a paso',
            color: Brand.greenDark,
            tint: Brand.greenTint,
            internal: true,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ManualScreen())),
          ),
          const SizedBox(height: 10),
          _contact(
            icon: BrandIcons.globe,
            title: 'Plataforma web',
            value: Uri.parse(AppConfig.supportWeb).host,
            onTap: () => _open(Uri.parse(AppConfig.supportWeb)),
          ),
        ],
      ),
    );
  }

  Widget _contact({
    required BrandIcons icon,
    required String title,
    required String value,
    required VoidCallback onTap,
    Color color = Brand.navy,
    Color tint = Brand.soft,
    bool highlight = false,
    bool internal = false,
  }) =>
      BrandCard(
        radius: 16,
        shadow: highlight,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        onTap: onTap,
        child: Row(children: [
          IconTile(icon, size: 44, color: color, background: tint),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ]),
          ),
          BrandIcon(internal ? BrandIcons.chevronRight : BrandIcons.external,
              size: 18, color: highlight ? Brand.greenDark : Brand.muted),
        ]),
      );
}
