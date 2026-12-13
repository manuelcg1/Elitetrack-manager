/// Configuración fija de la app EliteTrack.
class AppConfig {
  /// Versión visible de la app; debe coincidir con pubspec.yaml (lo revisa una prueba).
  static const version = '1.2.7';

  static const name = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'EliteTrack',
  );

  /// Servidor Traccar de EliteTrack. Para probar contra el ensayo se puede
  /// compilar con --dart-define=SERVER_URL=https://...
  static const serverUrl = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://app.elitetrack.site/',
  );

  /// Canal de notificaciones Android. Debe coincidir con la clave
  /// notificator.firebase.androidChannel del servidor.
  static const notificationChannelId = 'alertas_elitetrack';
  static const notificationChannelName = 'Alertas EliteTrack';

  /// Nombre del archivo en android/app/src/main/res/raw (sin extensión).
  static const notificationSound = 'alerta_elitetrack';

  /// Mapa base (teselas raster). Por defecto OpenStreetMap, igual que la capa
  /// "OpenStreetMap" de la web. Para mucho uso conviene un proveedor con clave
  /// (por ejemplo MapTiler): --dart-define=MAP_TILES=https://.../{z}/{x}/{y}.png
  static const mapTiles = String.fromEnvironment(
    'MAP_TILES',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  static const mapAttribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© OpenStreetMap',
  );

  /// Vista satelital (Esri World Imagery) y nombres de lugares encima.
  static const satelliteTiles = String.fromEnvironment(
    'SATELLITE_TILES',
    defaultValue:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
  );
  static const satelliteLabels = String.fromEnvironment(
    'SATELLITE_LABELS',
    defaultValue:
        'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
  );
  static const satelliteAttribution = String.fromEnvironment(
    'SATELLITE_ATTRIBUTION',
    defaultValue: 'Powered by Esri · Maxar, Earthstar Geographics',
  );

  /// Contacto de soporte de EliteTrack (pantalla "Ayuda y soporte").
  static const supportPhone = '51957262087';
  static const supportPhoneLabel = '+51 957 262 087';
  static const supportEmail = 'contacto@elitetrack.site';
  static const supportWeb = 'https://app.elitetrack.site/';

  /// Web de la empresa (Inicio: "Conoce más").
  static const companyWeb = 'https://www.elitetrack.site/';

  static Uri get serverUri {
    final uri = Uri.parse(serverUrl);
    final normalizedPath = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: normalizedPath);
  }
}
