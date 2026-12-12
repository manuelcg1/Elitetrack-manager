// Configuración de Firebase del proyecto propio "elitetrack-app".
// Valores tomados de android/app/google-services.json (paquete site.elitetrack.app).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return android;
    }
    throw UnsupportedError(
      'EliteTrack por ahora solo está configurada para Android.',
    );
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDalzgsq500NJ7pD8JIDrCZy1rsFAJ1qIw',
    appId: '1:422218739779:android:dd73807486b3b8ac0ba4f6',
    messagingSenderId: '422218739779',
    projectId: 'elitetrack-app',
    storageBucket: 'elitetrack-app.firebasestorage.app',
  );
}
