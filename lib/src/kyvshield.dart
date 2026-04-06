import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'config.dart';
import 'result.dart';
import 'webview_screen.dart';

/// Main SDK class for KyvShield Lite.
///
/// Use [Kyvshield.initKyc] to start the full KYC verification flow.
///
/// ```dart
/// final result = await Kyvshield.initKyc(
///   context: context,
///   config: KyvshieldConfig(
///     baseUrl: 'https://kyvshield.innolink.sn',
///     apiKey: 'your-api-key',
///   ),
///   flow: KyvshieldFlowConfig.full(),
/// );
///
/// if (result != null && result.success) {
///   print('KYC passed: ${result.overallStatus}');
/// }
/// ```
class Kyvshield {
  Kyvshield._();

  // ── Core KYC flow ────────────────────────────────────────────────────────

  /// Start the full KYC verification flow.
  ///
  /// This launches a full-screen WebView that loads the KyvShield Web SDK,
  /// runs the KYC flow, and returns the result via a JavaScript channel.
  ///
  /// Returns `null` if the user dismissed the flow without completing it.
  ///
  /// ## Parameters
  ///
  /// - [context]: The BuildContext for navigation
  /// - [config]: SDK configuration including API URL, API key, etc.
  /// - [flow]: Flow configuration defining capture steps and UI options
  ///
  /// ## Returns
  ///
  /// A [KYCResult] containing:
  /// - [KYCResult.success]: Whether the overall verification passed
  /// - [KYCResult.rectoResult]: Detailed recto analysis result
  /// - [KYCResult.versoResult]: Detailed verso analysis result
  /// - [KYCResult.faceResult]: Face verification result (if selfie was included)
  /// - [KYCResult.overallStatus]: Combined status (PASS, REVIEW, REJECT)
  static Future<KYCResult> initKyc({
    required BuildContext context,
    required KyvshieldConfig config,
    KyvshieldFlowConfig flow = const KyvshieldFlowConfig(),
  }) async {
    final result = await Navigator.of(context).push<KYCResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => KyvshieldWebViewScreen(config: config, flow: flow),
      ),
    );
    // Return error result if user dismissed (matches native SDK behavior)
    return result ?? KYCResult.error('User cancelled');
  }

  // ── Permission helpers ───────────────────────────────────────────────────

  /// Check and request camera permission.
  ///
  /// Returns `true` if the camera permission is granted.
  /// If not granted, requests it. If permanently denied, returns `false`.
  static Future<bool> checkCameraPermission() async {
    var status = await Permission.camera.status;
    if (status.isGranted) return true;

    status = await Permission.camera.request();
    if (status.isGranted) return true;

    return false;
  }

  /// Request camera permission and return whether it was granted.
  ///
  /// Call this before [initKyc] if you want to handle the permission prompt
  /// yourself. The WebView also requests permission internally via
  /// `onPermissionRequest`, so this is optional but recommended for a smoother
  /// UX.
  static Future<bool> requestCameraPermission() async {
    final status = await Permission.camera.request();
    return status.isGranted;
  }

  /// Whether camera permission is permanently denied (user must go to settings).
  static Future<bool> isCameraPermissionPermanentlyDenied() async {
    return await Permission.camera.isPermanentlyDenied;
  }

  /// Open app settings (useful when permission is permanently denied).
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }
}
