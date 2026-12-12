import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/firebase_options.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/screens/start_screen.dart';

const eliteNavy = Color(0xFF0B1F33);
const eliteGreen = Color(0xFF39FF14);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  await initializeDateFormatting('es');
  await PushService.instance.init();
  runApp(const MainApp());
}

final GlobalKey<ScaffoldMessengerState> messengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void showMessage(String text) {
  messengerKey.currentState?.showSnackBar(SnackBar(content: Text(text)));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: eliteNavy,
      brightness: brightness,
    ).copyWith(
      secondary: brightness == Brightness.dark ? eliteGreen : const Color(0xFF1E8C0A),
    );
    return ThemeData(colorScheme: scheme, useMaterial3: true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.name,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const StartScreen(),
    );
  }
}
