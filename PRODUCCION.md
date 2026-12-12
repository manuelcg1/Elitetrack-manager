# App EliteTrack (Android, APK) – Etapa 1

App propia de EliteTrack, distribuida como APK firmado (sin Play Store).

- Paquete (applicationId): `site.elitetrack.app`
- Servidor fijo: `https://app.elitetrack.site/`
- Firebase: proyecto `elitetrack-app` (`android/app/google-services.json`)
- Canal de notificaciones Android: `alertas_elitetrack`, con el sonido `res/raw/alerta_elitetrack`
- Basada en Traccar Manager (Apache License 2.0, ver `LICENSE.txt`)

## Pantallas (versión 1.1.0, diseño aprobado)

Barra inferior con 5 pestañas. Las que muestran vehículos solo aparecen a perfiles con `map` o `vehicles`.

| Pestaña | Qué muestra |
| --- | --- |
| Inicio | Resumen de hoy: vehículos, en movimiento, sin señal, alertas por tipo, mini mapa y últimas alertas. |
| Mapa | Flota en vivo (WebSocket `/api/socket`, el mismo de la web), búsqueda, filtros por estado y panel del vehículo. |
| Vehículos | Lista con búsqueda y filtros. Cada vehículo abre su detalle: velocidad, recorrido de hoy, encendido, seguir en vivo, recorrido, alertas y paradas. |
| Alertas | Hoy / 7 días / 30 días, conteo por tipo, por vehículo y lista. Desde el servidor si el perfil tiene `reports`; si no, los avisos push recibidos en el teléfono. |
| Más | Perfil, reportes (paradas, recorridos, alertas por vehículo), notificaciones y prueba de sonido, Administración (web dentro de la app, solo con permiso), acerca de y cerrar sesión. |

Recorrido: `/api/positions` de un día, con reproducción x1/x4/x8/x16. Paradas: `/api/reports/stops` si el
perfil tiene `reports` (con exportación a Excel), si no se calculan en la app (5 min o más quieto).
Tocar una alerta abre su ubicación en un mapa nativo.

Mapa base: OpenStreetMap, igual que una de las capas de la web. Sus servidores públicos son para uso
moderado; si la flota crece, conviene un proveedor con clave (por ejemplo MapTiler) y compilar con
`--dart-define=MAP_TILES=https://.../{z}/{x}/{y}.png --dart-define=MAP_ATTRIBUTION="© ..."`.

Diseño: colores de marca en `lib/theme/brand.dart`, íconos propios (`BrandIcons`), tipografías
Space Grotesk e Inter incluidas en `assets/fonts` (licencia OFL, visible en "Acerca de").
Vista previa de pantallas con datos de ejemplo:
`flutter test test/screens_preview_test.dart --update-goldens --dart-define=PREVIEWS=true` (genera `test/previews`).

Los perfiles salen de `/api/session` (`administrator`, `menuKeys`), con la misma regla que
`useMenuAccess` de la web. La app solo oculta opciones: los permisos los impone el servidor.

Push: al iniciar sesión la app registra el token FCM en el atributo de usuario
`notificationTokens` (igual que la web dentro de Traccar Manager, conserva los 2 tokens
anteriores). Al cerrar sesión lo quita. Tocar una notificación abre la ubicación del evento en el mapa de la app.

## Compilar

```powershell
cd C:\Users\Manuel\tesis\app\traccar-manager
flutter pub get
flutter build apk --release
```

El APK queda en `build\app\outputs\flutter-apk\app-release.apk`.

Para probar contra otro servidor (por ejemplo el ensayo publicado por HTTPS):

```powershell
flutter build apk --release --dart-define=SERVER_URL=https://servidor-de-ensayo/
```

## Firma del APK: respaldar el keystore PARA SIEMPRE

El APK se firma con:

- `android\elitetrack-release.jks` (keystore, alias `elitetrack`)
- `android\elitetrack-key.properties` (contraseñas)

Ninguno de los dos se sube a git (están en `.gitignore`).

**Si se pierde el keystore o su contraseña, nunca más se podrá publicar una actualización
de la app**: Android rechaza instalar una versión firmada con otra llave encima de la
instalada, y cada usuario tendría que desinstalar la app y volver a instalarla.

Respaldo recomendado (hacerlo hoy):

1. Copiar **los dos archivos** a dos lugares distintos fuera de este PC, por ejemplo un
   gestor de contraseñas (adjunto seguro) y un pendrive guardado.
2. No enviarlos por correo ni por chat, y no subirlos a repositorios.
3. Comprobar que el respaldo abre:
   `keytool -list -keystore elitetrack-release.jks -alias elitetrack`

El `upload-keystore.jks` / `key.properties` anterior no se tocó; si existe
`elitetrack-key.properties`, Gradle usa ese.

## Sonido y logo

- Sonido: `android/app/src/main/res/raw/alerta_elitetrack.mp3` (≈2,4 s, "New Notification 051"
  de Universfield en Pixabay, licencia de Pixabay: uso comercial sin atribución). Para
  cambiarlo: reemplazar ese archivo (mismo nombre, minúsculas, sin espacios), compilar y en
  los teléfonos **desinstalar y volver a instalar** (Android fija el sonido del canal la
  primera vez que se crea).
- Ícono de notificación: `res/drawable/ic_stat_notify.xml` es una silueta provisional (anillo
  con "ET"). Android exige una figura blanca sobre transparente; si la empresa entrega una
  versión monocroma del logo, se reemplaza.
- Ícono de la app: `assets/icon/logo.png` (logo EliteTrack). Para regenerarlo:
  `dart run flutter_launcher_icons`.

## Servidor (repo Elitetrack-web)

El servidor debe enviar por el canal `firebase` con la cuenta de servicio del proyecto
`elitetrack-app` y `notificator.firebase.androidChannel = alertas_elitetrack` (PR #28).
Los canales `traccar` (Traccar Manager) y `firebase` comparten `notificationTokens` y cada
uno borra los tokens que no reconoce: nunca activar ambos para el mismo usuario; migrar
usuario por usuario. Probar primero en el ensayo, nunca en producción sin aprobación.

## Instalar el APK en un Android

1. Pasar `app-release.apk` al teléfono (cable USB, Drive o WhatsApp a uno mismo).
2. Abrirlo y aceptar "Instalar apps de origen desconocido" para la app con que se abrió.
3. Abrir EliteTrack, iniciar sesión y **permitir notificaciones**.
4. Si tenía instalada la app oficial Traccar Manager, cerrar sesión en ella para que deje
   de registrar su token en el mismo usuario.
