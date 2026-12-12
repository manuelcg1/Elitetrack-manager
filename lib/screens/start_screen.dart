import 'package:flutter/material.dart';

import 'package:elite_track/screens/home_screen.dart';
import 'package:elite_track/screens/login_screen.dart';
import 'package:elite_track/traccar_api.dart';

/// Recupera la sesión guardada; si no hay, muestra el login.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    try {
      final user = await TraccarApi.instance.restoreSession();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => user != null ? const HomeScreen() : const LoginScreen(),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo conectar con el servidor.\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/icon/logo.png', width: 120),
              const SizedBox(height: 24),
              if (_error == null)
                const CircularProgressIndicator()
              else ...[
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _restore, child: const Text('Reintentar')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
