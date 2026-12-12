# App EliteTrack (Android, APK) – Etapa 1

App propia de EliteTrack, distribuida como APK firmado (sin Play Store).

- Paquete (applicationId): `site.elitetrack.app`
- Servidor fijo: `https://app.elitetrack.site/`
- Firebase: proyecto `elitetrack-app` (`android/app/google-services.json`)
- Canal de notificaciones Android: `alertas_elitetrack`, con el sonido `res/raw/alerta_elitetrack`
- Basada en Traccar Manager (Apache License 2.0, ver `LICENSE.txt`)

## Qué hace la etapa 1

| Sección | Quién la ve | Qué muestra |
| --- | --- | --- |
| Alertas | Todos | Eventos de las últimas 24 h desde el servidor si el perfil tiene `reports`; si no, los avisos push recibidos en el teléfono. "Ver ubicación" abre `/event/{id}` de la web. |
| Vehículos | Perfiles con `map` o `vehicles` | Lista simple con estado y última actualización (el mapa en vivo y el detalle son la etapa 2). |
| Administración | `administrator` o perfiles con `settings`, `geofences`, `reports`, `roles` o `monitoring` | La web `https://app.elitetrack.site` dentro de la app, con la misma sesión. |
| Cuenta | Todos | Datos del usuario y cerrar sesión. |

Los perfiles salen de `/api/session` (`administrator`, `menuKeys`), con la misma regla que
`useMenuAccess` de la web. La app solo oculta opciones: los permisos los impone el servidor.

Push: al iniciar sesión la app registra el token FCM en el atributo de usuario
`notificationTokens` (igual que la web dentro de Traccar Manager, conserva los 2 tokens
anteriores). Al cerrar sesión lo quita. Tocar una notificación abre la ubicación del evento.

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

- Sonido: `android/app/src/main/res/raw/alerta_elitetrack.wav` es **PROVISIONAL** (dos tonos
  generados). Para poner el de la empresa: borrar ese archivo y copiar el definitivo como
  `alerta_elitetrack.mp3` u `.ogg` (corto, 1–3 s, minúsculas, sin espacios), compilar y en
  los teléfonos de prueba **desinstalar y volver a instalar** (Android fija el sonido del
  canal la primera vez que se crea).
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
