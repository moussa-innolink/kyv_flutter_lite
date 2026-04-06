/// KyvShield Lite — WebView-based KYC SDK for Flutter.
///
/// Drop-in replacement for the native kyvshield SDK. Uses the KyvShield Web
/// SDK loaded from your API server, so no assets are bundled in this package.
///
/// ## Quick start
/// ```dart
/// import 'package:kyvshield_lite/kyvshield_lite.dart';
///
/// final config = KyvshieldConfig(
///   baseUrl: 'https://api.example.com',
///   apiKey: 'your-api-key',
/// );
///
/// final flow = KyvshieldFlowConfig.full();
///
/// final result = await Kyvshield.initKyc(context: context, config: config, flow: flow);
/// if (result != null && result.success) {
///   print('KYC passed: ${result.overallStatus}');
/// }
/// ```
library kyvshield_lite;

export 'src/config.dart';
export 'src/result.dart';
export 'src/kyvshield.dart';
