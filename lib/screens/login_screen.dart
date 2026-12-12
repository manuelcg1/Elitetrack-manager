import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/theme/brand.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/elite_logo.dart';

/// Inicio de sesión con el diseño aprobado: cabecera azul marino con el logo
/// y una tarjeta blanca con los campos.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Ingresa tu correo y contraseña');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await TraccarApi.instance.login(email, password);
      TextInput.finishAutofillContext();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ));
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'No se pudo conectar con el servidor');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgot() async {
    final api = TraccarApi.instance;
    var emailEnabled = false;
    try {
      emailEnabled = (await api.server())['emailEnabled'] == true;
    } catch (_) {}
    if (!mounted) return;
    if (emailEnabled) {
      await launchUrl(api.baseUri.resolve('reset-password'),
          mode: LaunchMode.externalApplication);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Olvidaste tu contraseña?'),
        content: const Text(
            'Comunícate con EliteTrack para que te asignen una nueva contraseña.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final headerHeight = math.max(250.0, media.size.height - 520);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Brand.navy,
        body: Stack(children: [
          // Eco del anillo del logo, muy tenue, detrás de la cabecera.
          Positioned(
            right: -150,
            top: -170,
            child: Opacity(
              opacity: .09,
              child: CustomPaint(size: const Size.square(520), painter: _RingEcho()),
            ),
          ),
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: headerHeight,
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const EliteLogo(size: 104),
                        const SizedBox(height: 16),
                        const EliteWordmark(fontSize: 32),
                        const SizedBox(height: 10),
                        Text('Tu flota, en tiempo real',
                            style: TextStyle(
                                fontSize: 14, color: Brand.onNavyMuted, letterSpacing: .2)),
                      ],
                    ),
                  ),
                ),
              ),
              SliverFillRemaining(hasScrollBody: false, child: _card(media)),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _card(MediaQueryData media) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(28, 32, 28, 20 + media.padding.bottom),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Iniciar sesión', style: Brand.title(26)),
            const SizedBox(height: 6),
            const Text('Ingresa con la cuenta que te entregó EliteTrack.',
                style: TextStyle(fontSize: 14, color: Brand.muted, height: 1.45)),
            const SizedBox(height: 22),
            _label('Correo o usuario'),
            _BrandField(
              controller: _email,
              icon: BrandIcons.user,
              hint: 'nombre@empresa.com',
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: 18),
            _label('Contraseña'),
            _BrandField(
              controller: _password,
              focusNode: _passwordFocus,
              icon: BrandIcons.lock,
              hint: 'Tu contraseña',
              obscure: _obscure,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              trailing: IconButton(
                tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: BrandIcon(_obscure ? BrandIcons.eye : BrandIcons.eyeOff,
                    size: 20, color: Brand.muted, stroke: 1.8),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _loading ? null : _forgot,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
                  textStyle: const TextStyle(
                      fontFamily: Brand.body, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _error == null
                  ? const SizedBox(height: 4)
                  : Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Brand.redTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(children: [
                        const BrandIcon(BrandIcons.alert, size: 18, color: Brand.redText),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_error!,
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: Brand.redText,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
            ),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  disabledBackgroundColor: Brand.navy2,
                  textStyle: const TextStyle(
                      fontFamily: Brand.body, fontSize: 16, fontWeight: FontWeight.w600),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Brand.green),
                      )
                    : const Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Ingresar', style: TextStyle(color: Colors.white)),
                        SizedBox(width: 10),
                        BrandIcon(BrandIcons.arrowRight, size: 18, color: Brand.green, stroke: 2.2),
                      ]),
              ),
            ),
            const Spacer(),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const BrandIcon(BrandIcons.shield, size: 14, color: Brand.muted, stroke: 2),
                const SizedBox(width: 8),
                Text('Conexión cifrada · ${TraccarApi.instance.baseUri.host}',
                    style: const TextStyle(fontSize: 12, color: Brand.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      );
}

class _BrandField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final BrandIcons icon;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  const _BrandField({
    required this.controller,
    required this.icon,
    required this.hint,
    this.focusNode,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.trailing,
  });

  @override
  State<_BrandField> createState() => _BrandFieldState();
}

class _BrandFieldState extends State<_BrandField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_changed);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 52,
      padding: EdgeInsets.only(left: 14, right: widget.trailing == null ? 14 : 2),
      decoration: BoxDecoration(
        color: Brand.field,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: focused ? Brand.greenDark : Brand.border, width: 1.5),
        boxShadow: focused
            ? [BoxShadow(color: Brand.green.withValues(alpha: .25), spreadRadius: 3)]
            : null,
      ),
      child: Row(children: [
        BrandIcon(widget.icon, size: 20, color: Brand.muted, stroke: 1.8),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            obscureText: widget.obscure,
            keyboardType: widget.keyboardType,
            autofillHints: widget.autofillHints,
            textInputAction: widget.textInputAction,
            onSubmitted: widget.onSubmitted,
            autocorrect: false,
            enableSuggestions: !widget.obscure,
            cursorColor: Brand.greenDark,
            style: const TextStyle(fontSize: 15, color: Brand.navy),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: const TextStyle(color: Color(0xFF94A3B3)),
              border: InputBorder.none,
              isCollapsed: true,
            ),
          ),
        ),
        if (widget.trailing != null) widget.trailing!,
      ]),
    );
  }
}

/// Los cuatro arcos del anillo del logo, como marca de agua.
class _RingEcho extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 400;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22 * s;
    final rect = Rect.fromCircle(center: Offset(200 * s, 200 * s), radius: 165 * s);
    for (var i = 0; i < 4; i++) {
      final start = (-25 + i * 90) * math.pi / 180;
      canvas.drawArc(rect, start, 50 * math.pi / 180, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
