import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/login_screen.dart';
import 'package:elite_track/traccar_api.dart';
import 'package:elite_track/widgets/elite_logo.dart';

/// Pantalla de carga: el logo se forma con la animación aprobada mientras se
/// recupera la sesión guardada. Si el servidor tarda, el anillo sigue girando.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> with TickerProviderStateMixin {
  late final AnimationController _form = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  Widget? _next;
  String? _error;

  @override
  void initState() {
    super.initState();
    _form.forward().whenComplete(_maybeContinue);
    _restore();
  }

  @override
  void dispose() {
    _form.dispose();
    _spin.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    if (_form.isCompleted) _spin.repeat();
    try {
      final user = await TraccarApi.instance.restoreSession();
      _next = user != null ? const HomeScreen() : const LoginScreen();
      _maybeContinue();
    } catch (e) {
      if (mounted) {
        _spin.stop();
        setState(() => _error = 'No se pudo conectar con el servidor.');
      }
    }
  }

  void _maybeContinue() {
    if (!mounted || !_form.isCompleted) return;
    final next = _next;
    if (next == null) {
      // Logo listo pero el servidor aún no responde: el anillo sigue girando.
      if (_error == null && !_spin.isAnimating) _spin.repeat();
      return;
    }
    _spin.stop();
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => next,
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: eliteLogoNavy,
        body: Stack(
          children: [
            Center(
              child: Transform.translate(
                offset: const Offset(0, -40),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_form, _spin]),
                  builder: (context, _) {
                    final t = _form.value;
                    final word = Curves.easeOut.transform(((t - .846) / .154).clamp(0.0, 1.0));
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          label: 'Cargando EliteTrack',
                          child: SizedBox.square(
                            dimension: 250,
                            child: CustomPaint(
                              painter: EliteLogoPainter(progress: t, spin: _spin.value),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Opacity(
                          opacity: word,
                          child: Transform.translate(
                            offset: Offset(0, 12 * (1 - word)),
                            child: const EliteWordmark(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: 56,
              child: _error == null
                  ? const Text(
                      'Conectando de forma segura…',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFA9B8C8), fontSize: 13, letterSpacing: .3),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white)),
                        const SizedBox(height: 12),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: eliteLogoGreen,
                            foregroundColor: eliteLogoNavy,
                          ),
                          onPressed: _restore,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
