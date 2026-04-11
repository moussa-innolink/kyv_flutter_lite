import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'config.dart';
import 'result.dart';

// Version of the KyvShield Web SDK to load from the server.
const String _SDK_VERSION = '0.0.4';

/// Full-screen WebView that bootstraps the KyvShield Web SDK and waits for
/// the JS-to-Flutter bridge callback.
///
/// This widget is pushed as a full-screen route by [Kyvshield.initKyc] and
/// automatically pops itself once a result (or error) is received from the
/// Web SDK.
///
/// While the WebView loads the SDK JS bundle, a native Flutter loading
/// animation is displayed (shield icon with pulsing rings in the user's
/// primary color). The overlay fades out once the page finishes loading.
class KyvshieldWebViewScreen extends StatefulWidget {
  final KyvshieldConfig config;
  final KyvshieldFlowConfig flow;

  const KyvshieldWebViewScreen({
    super.key,
    required this.config,
    required this.flow,
  });

  @override
  State<KyvshieldWebViewScreen> createState() =>
      _KyvshieldWebViewScreenState();
}

class _KyvshieldWebViewScreenState extends State<KyvshieldWebViewScreen>
    with SingleTickerProviderStateMixin {
  late final WebViewController _controller;
  bool _resultReceived = false;
  bool _pageLoaded = false;

  // Loading animation
  late final AnimationController _pulseController;

  Color get _primaryColor =>
      widget.config.theme?.primaryColor ?? const Color(0xFFEF8352);

  bool get _isDark =>
      widget.config.theme?.brightness == Brightness.dark;

  Color get _bgColor =>
      _isDark ? const Color(0xFF0F172A) : Colors.white;

  Color get _textColor =>
      _isDark ? Colors.white : Colors.grey[600]!;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();

    // Platform-specific WebView params for camera, localStorage, media, etc.
    late final PlatformWebViewControllerCreationParams params;
    if (Platform.isIOS) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    _controller = WebViewController.fromPlatformCreationParams(
      params,
      onPermissionRequest: (request) {
        _log('🔐 Permission request: ${request.types}');
        request.grant();
      },
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(false)
      ..setBackgroundColor(_bgColor);

    // Android-specific: enable all web features needed by the SDK
    if (_controller.platform is AndroidWebViewController) {
      final android = _controller.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
      android.setGeolocationEnabled(false);
      // Enable Web SQL / IndexedDB database storage
      android.setOnShowFileSelector((params) async => []);
      AndroidWebViewController.enableDebugging(widget.config.enableLog);
      _log('🤖 Android WebView configured (DOM storage, database, media, debug)');
    }

    // iOS-specific: enable database + inline media
    if (_controller.platform is WebKitWebViewController) {
      _log('🍎 iOS WebView configured (inline media, no user action required)');
    }

    // Set user agent: keep default system UA + append KyvShield identifier
    _controller.getUserAgent().then((defaultUA) {
      final ua = '${defaultUA ?? ''} KyvShield/1.0';
      _controller.setUserAgent(ua);
      _log('🌍 User-Agent: $ua');
    });

    _controller
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            _log('📡 Page started: $url');
          },
          onPageFinished: (url) {
            _log('✅ Page finished: $url');
            // Delay 500ms extra so the SDK UI has time to render before removing overlay
            if (mounted && !_pageLoaded) {
              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted && !_pageLoaded) {
                  setState(() => _pageLoaded = true);
                }
              });
            }
          },
          onNavigationRequest: (request) {
            _log('🔗 Navigation: ${request.url} (isMainFrame: ${request.isMainFrame})');
            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            _log('❌ WebResource error: [${error.errorCode}] ${error.description} (url: ${error.url ?? 'N/A'}, type: ${error.errorType})');
          },
          onHttpError: (error) {
            _log('⚠️ HTTP ${error.response?.statusCode}: ${error.request?.uri}');
          },
        ),
      )
      // Log all console messages from JS
      ..setOnConsoleMessage((message) {
        _log('🌐 JS [${message.level.name}]: ${message.message}');
      })
      ..addJavaScriptChannel(
        'KyvShieldBridge',
        onMessageReceived: _onBridgeMessage,
      )
      ..loadHtmlString(_buildHtml(), baseUrl: widget.config.baseUrl);

    _log('HTML template loaded (${_buildHtml().length} chars)');
  }

  @override
  void dispose() {
    // Restore default status bar style
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    _pulseController.dispose();
    super.dispose();
  }

  // ── HTML generation ──────────────────────────────────────────────────────

  String _buildHtml() {
    final cfg = widget.config;
    final flow = widget.flow;

    final sdkConfig = <String, dynamic>{
      'baseUrl': cfg.baseUrl,
      'apiKey': cfg.apiKey,
      'apiVersion': cfg.apiVersion,
      'enableLog': cfg.enableLog,
      'timeoutSeconds': cfg.timeoutSeconds,
    };

    // Serialize ALL theme colors (not just primaryColor)
    if (cfg.theme != null) {
      final t = cfg.theme!;
      final themeMap = <String, dynamic>{};
      if (t.primaryColor != null) themeMap['primaryColor'] = t.hexString;
      if (t.successColor != null) themeMap['successColor'] = '#${(t.successColor!.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      if (t.warningColor != null) themeMap['warningColor'] = '#${(t.warningColor!.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      if (t.errorColor != null) themeMap['errorColor'] = '#${(t.errorColor!.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      if (t.brightness != null) {
        themeMap['themeMode'] = t.brightness == Brightness.dark ? 'dark' : 'light';
      }
      if (themeMap.isNotEmpty) sdkConfig['theme'] = themeMap;
    }
    // Serialize clientId if set
    if (cfg.clientId != null) sdkConfig['clientId'] = cfg.clientId;

    final sdkFlow = <String, dynamic>{
      'steps': flow.stepsAsStrings,
      'challengeMode': flow.challengeMode.name,
      'language': flow.language,
      'showIntroPage': flow.showIntroPage,
      'showInstructionPages': flow.showInstructionPages,
      'showResultPage': flow.showResultPage,
      'showSuccessPerStep': flow.showSuccessPerStep,
      'requireFaceMatch': flow.requireFaceMatch,
      'requireAml': flow.requireAml,
      'playChallengeAudio': flow.playChallengeAudio,
      'maxChallengeAudioPlay': flow.maxChallengeAudioPlay.count,
      'pauseBetweenAudioPlay': flow.pauseBetweenAudioPlay.inMilliseconds,
      'selfieDisplayMode': flow.selfieDisplayMode.name,
      'documentDisplayMode': flow.documentDisplayMode.name,
    };
    if (flow.target != null) {
      // Use snake_case keys — JS SDK's kyvshieldDocumentFromJson expects snake_case
      final sides = flow.target!.supportedSides;
      sdkFlow['target'] = {
        'doc_type': flow.target!.docType,
        'document_category': flow.target!.category,
        'document_category_label': flow.target!.categoryLabel,
        'name': flow.target!.name,
        'country': flow.target!.country,
        'country_name': flow.target!.countryName,
        'enabled': flow.target!.enabled,
        'supported_sides': {
          'has_recto': sides.hasRecto,
          'has_verso': sides.hasVerso,
          'recto_min_char_ocr': sides.rectoMinCharOcr,
          'recto_min_block_ocr': sides.rectoMinBlockOcr,
          'recto_min_char_ocr_web': sides.rectoMinCharOcrWeb,
          'recto_min_block_ocr_web': sides.rectoMinBlockOcrWeb,
          'verso_min_char_ocr': sides.versoMinCharOcr,
          'verso_min_block_ocr': sides.versoMinBlockOcr,
          'verso_min_char_ocr_web': sides.versoMinCharOcrWeb,
          'verso_min_block_ocr_web': sides.versoMinBlockOcrWeb,
        },
      };
    }
    if (flow.kycIdentifier != null) {
      sdkFlow['kycIdentifier'] = flow.kycIdentifier;
    }
    if (flow.stepChallengeModes.isNotEmpty) {
      sdkFlow['stepChallengeModes'] = {
        for (final e in flow.stepChallengeModes.entries)
          e.key.name: e.value.name,
      };
    }

    final configJson = jsonEncode(sdkConfig);
    final flowJson = jsonEncode(sdkFlow);
    final sdkUrl =
        '${cfg.baseUrl}/static/sdk/kyvshield.min.js';

    // Background color adapts to dark/light theme
    final htmlBg = _isDark ? '#0F172A' : '#FFFFFF';
    final spinnerTrack = _isDark ? '#334155' : '#F1F5F9';
    final spinnerText = _isDark ? '#94A3B8' : '#94A3B8';
    final c = _primaryColor;
    final primaryHex = '#${c.value.toRadixString(16).substring(2).toUpperCase()}';

    // The HTML has NO visible loading overlay — the Flutter overlay handles it.
    return '''<!DOCTYPE html>
<html lang="${flow.language}">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport"
        content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <title>KyvShield KYC</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body { width: 100%; height: 100%; background: $htmlBg; overflow: hidden; }
    #kyc-root { width: 100%; height: 100%; }
    /* HTML loading — pulsing rings animation */
    #html-loading {
      position: fixed;
      inset: 0;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      background: $htmlBg;
      z-index: 9999;
      gap: 24px;
    }
    .pulse-container { position: relative; width: 100px; height: 100px; display: flex; align-items: center; justify-content: center; }
    .pulse-ring { position: absolute; border: 2px solid $primaryHex; border-radius: 50%; animation: pulse-expand 2.4s ease-out infinite; }
    .pulse-ring:nth-child(1) { width: 90px; height: 90px; animation-delay: 0s; }
    .pulse-ring:nth-child(2) { width: 70px; height: 70px; animation-delay: 0.4s; }
    .pulse-ring:nth-child(3) { width: 50px; height: 50px; animation-delay: 0.8s; }
    @keyframes pulse-expand { 0% { transform: scale(0.5); opacity: 0.6; } 100% { transform: scale(1.4); opacity: 0; } }
    .loading-dots { display: flex; gap: 8px; align-items: center; }
    .loading-dot { width: 8px; height: 8px; border-radius: 50%; background: $primaryHex; animation: dot-bounce 1.4s ease-in-out infinite; }
    .loading-dot:nth-child(1) { animation-delay: 0s; }
    .loading-dot:nth-child(2) { animation-delay: 0.2s; }
    .loading-dot:nth-child(3) { animation-delay: 0.4s; }
    @keyframes dot-bounce { 0%, 80%, 100% { opacity: 0.3; transform: scale(0.8); } 40% { opacity: 1; transform: scale(1.2); } }
    .html-loading-text { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; font-size: 14px; color: $primaryHex; letter-spacing: 0.5px; }
    #error-overlay {
      display: none;
      position: fixed;
      inset: 0;
      background: #0D0D0D;
      color: #fff;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      align-items: center;
      justify-content: center;
      flex-direction: column;
      gap: 16px;
      padding: 32px;
      text-align: center;
      z-index: 9998;
    }
    #error-overlay.visible { display: flex; }
    #error-msg { color: #EF4444; font-size: 14px; word-break: break-word; }
    #retry-btn {
      padding: 12px 24px;
      background: #EF8352;
      color: #fff;
      border: none;
      border-radius: 8px;
      font-size: 16px;
      cursor: pointer;
    }
  </style>
</head>
<body>
  <div id="html-loading">
    <div class="pulse-container">
      <div class="pulse-ring"></div>
      <div class="pulse-ring"></div>
      <div class="pulse-ring"></div>
    </div>
    <div class="loading-dots">
      <div class="loading-dot"></div>
      <div class="loading-dot"></div>
      <div class="loading-dot"></div>
    </div>
    <span class="html-loading-text">Chargement…</span>
  </div>

  <div id="error-overlay">
    <p>Une erreur est survenue.</p>
    <p id="error-msg"></p>
    <button id="retry-btn" onclick="location.reload()">Réessayer</button>
  </div>

  <div id="kyc-root"></div>

  <script src="$sdkUrl" onerror="onSdkLoadError()"></script>

  <script>
    // ── Uint8Array → base64 conversion ──
    // JSON.stringify(Uint8Array) produces {"0":255,"1":216,...} which is ~10x
    // larger than base64. This helper recursively converts all Uint8Array and
    // ArrayBuffer values to base64 strings before serialisation, so the Dart
    // side can use the fast base64Decode path in _parseBytes.
    function _u8ToB64(u8) {
      // u8 must be a Uint8Array
      var bin = '';
      var len = u8.length;
      for (var i = 0; i < len; i++) bin += String.fromCharCode(u8[i]);
      return btoa(bin);
    }
    function _prepareForBridge(obj) {
      if (obj === null || obj === undefined) return obj;
      if (obj instanceof Uint8Array) return _u8ToB64(obj);
      if (obj instanceof ArrayBuffer) return _u8ToB64(new Uint8Array(obj));
      if (Array.isArray(obj)) return obj.map(_prepareForBridge);
      if (typeof obj === 'object' && obj.constructor === Object) {
        var out = {};
        for (var k in obj) {
          if (obj.hasOwnProperty(k)) out[k] = _prepareForBridge(obj[k]);
        }
        return out;
      }
      return obj;
    }

    // ── Bridge setup ──
    // Add onResult to the Flutter-injected KyvShieldBridge channel
    // (don't overwrite — Flutter's postMessage must survive)
    (function() {
      var _origBridge = window.KyvShieldBridge;
      if (!_origBridge) _origBridge = {};
      _origBridge.onResult = function(jsonStr) {
        var msg = typeof jsonStr === 'string' ? jsonStr : JSON.stringify(jsonStr);
        if (_origBridge.postMessage) {
          _origBridge.postMessage(msg);
        } else {
          console.error('[KyvShieldBridge] postMessage not available');
        }
      };
      window.KyvShieldBridge = _origBridge;
    })();

    function showError(msg) {
      var hl = document.getElementById('html-loading');
      if (hl) hl.style.display = 'none';
      var overlay = document.getElementById('error-overlay');
      overlay.classList.add('visible');
      document.getElementById('error-msg').textContent = msg || '';
      var errPayload = JSON.stringify({
        success: false,
        overall_status: 'ERROR',
        error_message: msg || 'Unknown SDK error'
      });
      try { KyvShieldBridge.postMessage(errPayload); } catch(e) {}
    }

    function onSdkLoadError() {
      showError('Impossible de charger le SDK depuis le serveur ($sdkUrl).');
    }

    // ── Preload model + audio while user reads intro/instructions ──────────
    function preloadResources() {
      try {
        if (typeof KyvShield === 'undefined') return;
        if (KyvShield.FaceLandmarkerService && KyvShield.FaceLandmarkerService.preloadModel) {
          KyvShield.FaceLandmarkerService.preloadModel();
          console.log('[KyvShield] FaceLandmarker model preload initiated');
        }
        if (KyvShield.KyvSoundHelper) {
          KyvShield.KyvSoundHelper.setBasePath('${cfg.baseUrl}/static/sdk/assets/sounds');
          KyvShield.KyvSoundHelper.setChallengeBasePath('${cfg.baseUrl}/static/sdk/assets/challenges');
          KyvShield.KyvSoundHelper.setEnabled(true);
          KyvShield.KyvSoundHelper.preloadChallengeAudio('${flow.language}');
          console.log('[KyvShield] Audio preload initiated (${flow.language})');
        }
      } catch(e) { console.warn('[KyvShield] Preload error:', e); }
    }
    preloadResources();

    async function bootstrapKyc() {
      try {
        if (typeof KyvShield === 'undefined') {
          showError('KyvShield SDK introuvable après chargement du script.');
          return;
        }
        // Hide HTML loading spinner — SDK is about to mount
        var htmlLoading = document.getElementById('html-loading');
        if (htmlLoading) htmlLoading.style.display = 'none';

        var config = $configJson;
        var flow   = $flowJson;
        var result = await KyvShield.initKyc(config, flow);

        // Convert Uint8Arrays to base64 before JSON.stringify
        // This reduces payload ~10x (130K-key objects → compact base64 strings)
        if (typeof result === 'object' && result !== null) {
          result = _prepareForBridge(result);
        }

        window.KyvShieldBridge.onResult(
          typeof result === 'string' ? result : JSON.stringify(result)
        );
      } catch (err) {
        showError(err && err.message ? err.message : String(err));
      }
    }

    window.addEventListener('load', function() {
      bootstrapKyc();
    });
  </script>
</body>
</html>''';
  }

  // ── Bridge message handler ───���───────────────────────────────────────────

  void _onBridgeMessage(JavaScriptMessage message) {
    if (_resultReceived) return;
    _resultReceived = true;

    final raw = message.message;
    _log('📨 Bridge received (${raw.length} chars)');
    // Log first 800 chars for diagnostics (not the full multi-MB payload)
    _log('📨 Preview: ${raw.substring(0, raw.length.clamp(0, 800))}');

    final result = KYCResult.fromJsonString(raw);

    _log('📨 Parsed: success=${result.success}, status=${result.overallStatus}, error=${result.errorMessage}');
    _log('📨 Selfie: ${result.selfieResult != null}, Recto: ${result.rectoResult != null}, Verso: ${result.versoResult != null}');
    if (result.selfieResult != null) {
      _log('📨   selfie: live=${result.selfieResult!.isLive}, capturedImage=${result.selfieResult!.capturedImage?.length ?? 0} bytes');
    }
    if (result.rectoResult != null) {
      _log('📨   recto: status=${result.rectoResult!.status}, alignedDoc=${result.rectoResult!.alignedDocument?.length ?? 0} bytes, fields=${result.rectoResult!.extraction?.fields.length ?? 0}, photos=${result.rectoResult!.extractedPhotos.length}, faceMatch=${result.rectoResult!.faceVerification?.isMatch}');
    }
    if (result.versoResult != null) {
      _log('📨   verso: status=${result.versoResult!.status}, alignedDoc=${result.versoResult!.alignedDocument?.length ?? 0} bytes, fields=${result.versoResult!.extraction?.fields.length ?? 0}, photos=${result.versoResult!.extractedPhotos.length}');
    }

    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  // ── UI ──────���────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Status bar adapts to theme mode
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: _bgColor,
      statusBarIconBrightness: _isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: _isDark ? Brightness.dark : Brightness.light,
    ));

    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: _bgColor,
        extendBodyBehindAppBar: true,
        extendBody: true,
        body: Stack(
          children: [
            // WebView — full screen with SafeArea (respects status bar)
            Positioned.fill(
              child: SafeArea(
                child: WebViewWidget(controller: _controller),
              ),
            ),

            // Native loading overlay — fades out when page finishes loading
            if (!_pageLoaded)
              _KyvshieldLoadingOverlay(
                primaryColor: _primaryColor,
                bgColor: _bgColor,
                textColor: _textColor,
                pulseController: _pulseController,
              ),
          ],
        ),
      ),
    );
  }

  void _log(String msg) {
    if (widget.config.enableLog) {
      // ignore: avoid_print
      print('[KyvShieldLite] $msg');
    }
  }
}

// ════════════════════════════════════════���════════════════════════════════════
// Loading Overlay — shield icon with pulsing rings + orbital dots
// ═════════════════════════════════════════════════════════════════════════════

class _KyvshieldLoadingOverlay extends StatelessWidget {
  final Color primaryColor;
  final Color bgColor;
  final Color textColor;
  final AnimationController pulseController;

  const _KyvshieldLoadingOverlay({
    required this.primaryColor,
    required this.bgColor,
    required this.textColor,
    required this.pulseController,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 400),
      child: Container(
        color: bgColor,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Animated shield with pulsing rings
              SizedBox(
                width: 140,
                height: 140,
                child: AnimatedBuilder(
                  animation: pulseController,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: _ShieldPulsePainter(
                        progress: pulseController.value,
                        color: primaryColor,
                      ),
                      child: child,
                    );
                  },
                  child: const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 28),
              // Text
              Text(
                'Initialisation…',
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 16),
              // Animated dots
              SizedBox(
                height: 8,
                child: AnimatedBuilder(
                  animation: pulseController,
                  builder: (context, _) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(3, (i) {
                        final delay = i * 0.2;
                        final t = ((pulseController.value - delay) % 1.0)
                            .clamp(0.0, 1.0);
                        final scale = 0.5 + 0.5 * math.sin(t * math.pi);
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Transform.scale(
                            scale: scale,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.4 + 0.6 * scale),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Custom Painter — pulsing concentric rings + orbital dots
// ═══════════════════════════════════════════════════��═════════════════════════

class _ShieldPulsePainter extends CustomPainter {
  final double progress;
  final Color color;

  _ShieldPulsePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 3 pulsing rings (staggered)
    for (int i = 0; i < 3; i++) {
      final ringProgress = ((progress + i * 0.33) % 1.0);
      final radius = 28.0 + ringProgress * 38.0;
      final opacity = (1.0 - ringProgress).clamp(0.0, 0.6);

      final paint = Paint()
        ..color = color.withOpacity(opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      canvas.drawCircle(center, radius, paint);
    }

    // 4 orbital dots
    for (int i = 0; i < 4; i++) {
      final angle = (progress * 2 * math.pi) + (i * math.pi / 2);
      final orbitRadius = 50.0;
      final x = center.dx + orbitRadius * math.cos(angle);
      final y = center.dy + orbitRadius * math.sin(angle);

      final dotPaint = Paint()
        ..color = color.withOpacity(0.6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

      canvas.drawCircle(Offset(x, y), 3, dotPaint);

      // Core
      canvas.drawCircle(
        Offset(x, y),
        1.5,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShieldPulsePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
