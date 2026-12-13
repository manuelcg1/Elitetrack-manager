import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:elite_track/app_config.dart';
import 'package:elite_track/firebase_options.dart';
import 'package:elite_track/push_service.dart';
import 'package:elite_track/widgets/fleet_map.dart';
import 'package:elite_track/screens/start_screen.dart';
import 'package:elite_track/theme/brand.dart';

const eliteNavy = Color(0xFF0B1F33);
const eliteGreen = Color(0xFF39FF14);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  await initializeDateFormatting('es');
  await PushService.instance.init();
  await MapStyle.load();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'SpaceGrotesk']) {
      yield LicenseEntryWithLineBreaks(
          [font], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
  });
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.name,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      theme: Brand.theme(),
      themeMode: ThemeMode.light,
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
