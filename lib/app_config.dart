/// Configuración fija de la app EliteTrack.
class AppConfig {
  /// Versión visible de la app; debe coincidir con pubspec.yaml (lo revisa una prueba).
  static const version = '1.2.13';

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

  /// Clave de ArcGIS Location Platform para el mapa híbrido. No se guarda en el
  /// repositorio: se compila con --dart-define-from-file=../esri-clave.json.
  /// Sin clave la app solo ofrece el mapa de calles.
  static const esriKey = String.fromEnvironment('ESRI_KEY');
  static const hybridEnabled = esriKey != '';

  /// Dominio autorizado en la clave (campo "Referrers").
  static const esriReferrer = 'https://app.elitetrack.site/';

  /// Mapa híbrido: imagen satelital (256 px) con calles y nombres encima (512 px).
  static const hybridImagery =
      'https://ibasemaps-api.arcgis.com/arcgis/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}?token={token}';
  static const hybridLabels =
      'https://static-map-tiles-api.arcgis.com/arcgis/rest/services/static-basemap-tiles-service/v1/arcgis/imagery/labels/static/tile/{z}/{y}/{x}?language=es&token={token}';
  static const hybridAttribution =
      'Powered by Esri · Vantor, Earthstar Geographics, TomTom, Garmin, © OpenStreetMap';
  static const hybridSources =
      'Imágenes: Esri, Vantor, GeoEye, Earthstar Geographics, CNES/Airbus DS, USDA, USGS, AeroGRID, IGN y la comunidad de usuarios SIG.\n\n'
      'Calles y nombres: Esri, TomTom, Garmin, FAO, NOAA, USGS, © colaboradores de OpenStreetMap y la comunidad de usuarios SIG.';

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
