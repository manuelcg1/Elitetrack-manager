import 'dart:collection';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:elite_track/traccar_api.dart';

/// La web de EliteTrack dentro de la app, con la misma sesión (cookie
/// JSESSIONID) que la parte nativa. Se usa para "Administración" y para ver
/// la ubicación de una alerta (/event/{id}).
class WebScreen extends StatefulWidget {
  /// Ruta relativa al servidor, por ejemplo "event/123". Vacía = inicio.
  final String path;
  final String? title;

  /// true cuando va dentro de la pestaña "Administración" (sin AppBar propia).
  final bool embedded;

  const WebScreen({super.key, this.path = '', this.title, this.embedded = false});

  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  InAppWebViewController? _controller;
  bool _ready = false;
  double _progress = 0;
  String? _error;

  Uri get _base => TraccarApi.instance.baseUri;

  @override
  void initState() {
    super.initState();
    _prepareSession();
  }

  Future<void> _prepareSession() async {
    final cookie = TraccarApi.instance.sessionCookie;
    if (cookie != null) {
      final value = cookie.split('=').skip(1).join('=');
      await CookieManager.instance().setCookie(
        url: WebUri(_base.toString()),
        name: 'JSESSIONID',
        value: value,
        path: '/',
        isSecure: _base.scheme == 'https',
        isHttpOnly: true,
      );
    }
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _shareFile(String fileName, List<int> bytes) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
  }

  Future<bool> _handleBack() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return false;
    }
    return true;
  }

  Widget _webView() {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 64),
            const SizedBox(height: 16),
            Text('No se pudo abrir la web.\n$_error', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                setState(() => _error = null);
                _controller?.reload();
              },
              child: const Text('Reintentar'),
            ),
          ]),
        ),
      );
    }
    return Stack(children: [
      InAppWebView(
        initialUrlRequest: URLRequest(url: WebUri(_base.resolve(widget.path).toString())),
        initialSettings: InAppWebViewSettings(
          javaScriptEnabled: true,
          useShouldOverrideUrlLoading: true,
          supportZoom: false,
          builtInZoomControls: false,
          thirdPartyCookiesEnabled: false,
        ),
        // Los reportes Excel se generan como Blob en la web: se capturan
        // y se comparten con el menú de Android.
        initialUserScripts: UnmodifiableListView<UserScript>([
          UserScript(
            source: '''
              (function() {
                const excelType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
                const original = URL.createObjectURL;
                URL.createObjectURL = function(object) {
                  if (object instanceof Blob && object.type === excelType) {
                    const reader = new FileReader();
                    reader.onload = function() {
                      if (window.flutter_inappwebview) {
                        window.flutter_inappwebview.callHandler('eliteDownload', reader.result.split(',')[1]);
                      }
                    };
                    reader.readAsDataURL(object);
                  }
                  return original.apply(this, arguments);
                };
              })();
            ''',
            injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          ),
        ]),
        onWebViewCreated: (controller) {
          _controller = controller;
          controller.addJavaScriptHandler(
            handlerName: 'eliteDownload',
            callback: (args) {
              if (args.isNotEmpty) {
                try {
                  final stamp = DateTime.now().millisecondsSinceEpoch;
                  _shareFile('reporte_$stamp.xlsx', base64Decode(args.first.toString()));
                } catch (e) {
                  developer.log('Failed to save download', error: e);
                }
              }
              return null;
            },
          );
        },
        onProgressChanged: (_, progress) => setState(() => _progress = progress / 100),
        shouldOverrideUrlLoading: (controller, action) async {
          final target = action.request.url;
          if (target == null) return NavigationActionPolicy.ALLOW;
          final uri = Uri.parse(target.toString());
          if (uri.scheme != 'http' && uri.scheme != 'https' && uri.scheme != 'about' &&
              uri.scheme != 'blob' && uri.scheme != 'data') {
            launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationActionPolicy.CANCEL;
          }
          if ((uri.scheme == 'http' || uri.scheme == 'https') &&
              uri.authority != _base.authority) {
            launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationActionPolicy.CANCEL;
          }
          return NavigationActionPolicy.ALLOW;
        },
        onReceivedError: (controller, request, error) {
          if (request.isForMainFrame == true &&
              error.type != WebResourceErrorType.CANCELLED) {
            setState(() => _error = error.description);
          }
        },
        onRenderProcessGone: (controller, detail) => controller.reload(),
      ),
      if (_progress < 1) LinearProgressIndicator(value: _progress),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final body = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _handleBack()) {
          if (!widget.embedded && navigator.canPop()) {
            navigator.pop();
          } else if (widget.embedded) {
            SystemNavigator.pop();
          }
        }
      },
      child: _webView(),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? 'EliteTrack')),
      body: SafeArea(child: body),
    );
  }
}
