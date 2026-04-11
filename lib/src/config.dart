import 'dart:ui' show Brightness, Color;

// ═════════════════════════════════════════════════════════════════════════════
// Document model classes
// ═════════════════════════════════════════════════════════════════════════════

/// Supported sides for a document + OCR detection thresholds
class KyvshieldDocumentSides {
  final bool hasRecto;
  final bool hasVerso;
  // OCR detection thresholds (from ES supported_sides)
  final int rectoMinCharOcr;
  final int rectoMinBlockOcr;
  final int rectoMinCharOcrWeb;
  final int rectoMinBlockOcrWeb;
  final int versoMinCharOcr;
  final int versoMinBlockOcr;
  final int versoMinCharOcrWeb;
  final int versoMinBlockOcrWeb;

  const KyvshieldDocumentSides({
    required this.hasRecto,
    required this.hasVerso,
    this.rectoMinCharOcr = 0,
    this.rectoMinBlockOcr = 0,
    this.rectoMinCharOcrWeb = 0,
    this.rectoMinBlockOcrWeb = 0,
    this.versoMinCharOcr = 0,
    this.versoMinBlockOcr = 0,
    this.versoMinCharOcrWeb = 0,
    this.versoMinBlockOcrWeb = 0,
  });

  /// Get min char threshold for a side (native)
  int minCharOcr(String side) => side == 'verso' ? versoMinCharOcr : rectoMinCharOcr;

  /// Get min block threshold for a side (native)
  int minBlockOcr(String side) => side == 'verso' ? versoMinBlockOcr : rectoMinBlockOcr;

  factory KyvshieldDocumentSides.fromJson(Map<String, dynamic> json) {
    return KyvshieldDocumentSides(
      hasRecto: json['has_recto'] as bool? ?? false,
      hasVerso: json['has_verso'] as bool? ?? false,
      rectoMinCharOcr: json['recto_min_char_ocr'] as int? ?? 0,
      rectoMinBlockOcr: json['recto_min_block_ocr'] as int? ?? 0,
      rectoMinCharOcrWeb: json['recto_min_char_ocr_web'] as int? ?? 0,
      rectoMinBlockOcrWeb: json['recto_min_block_ocr_web'] as int? ?? 0,
      versoMinCharOcr: json['verso_min_char_ocr'] as int? ?? 0,
      versoMinBlockOcr: json['verso_min_block_ocr'] as int? ?? 0,
      versoMinCharOcrWeb: json['verso_min_char_ocr_web'] as int? ?? 0,
      versoMinBlockOcrWeb: json['verso_min_block_ocr_web'] as int? ?? 0,
    );
  }
}

/// Physical characteristics of a document (dimensions, material, etc.)
class PhysicalCharacteristics {
  final String format;
  final String dimensions;
  final double dimensionWidth;
  final double dimensionHeight;
  final String material;
  final String corners;
  final double aspectRatio;
  final String? thickness;
  final int? pages;

  const PhysicalCharacteristics({
    required this.format,
    required this.dimensions,
    required this.dimensionWidth,
    required this.dimensionHeight,
    required this.material,
    required this.corners,
    required this.aspectRatio,
    this.thickness,
    this.pages,
  });

  factory PhysicalCharacteristics.fromJson(Map<String, dynamic> json) {
    return PhysicalCharacteristics(
      format: json['format'] as String? ?? '',
      dimensions: json['dimensions'] as String? ?? '',
      dimensionWidth: (json['dimension_width'] as num?)?.toDouble() ?? 0,
      dimensionHeight: (json['dimension_height'] as num?)?.toDouble() ?? 0,
      material: json['material'] as String? ?? '',
      corners: json['corners'] as String? ?? '',
      aspectRatio: (json['aspect_ratio'] as num?)?.toDouble() ?? 0,
      thickness: json['thickness'] as String?,
      pages: json['pages'] as int?,
    );
  }
}

/// Document type model from /api/v1/documents
/// Contains basic info about a supported document type
class KyvshieldDocument {
  final String docType;
  final String category;
  final String categoryLabel;
  final String name;
  final String country;
  final String countryName;
  final bool enabled;
  final KyvshieldDocumentSides supportedSides;
  final PhysicalCharacteristics? physicalCharacteristics;

  const KyvshieldDocument({
    required this.docType,
    required this.category,
    required this.categoryLabel,
    required this.name,
    required this.country,
    required this.countryName,
    required this.enabled,
    required this.supportedSides,
    this.physicalCharacteristics,
  });

  factory KyvshieldDocument.fromJson(Map<String, dynamic> json) {
    return KyvshieldDocument(
      docType: json['doc_type'] as String? ?? '',
      category: json['document_category'] as String? ?? '',
      categoryLabel: json['document_category_label'] as String? ?? '',
      name: json['name'] as String? ?? '',
      country: json['country'] as String? ?? '',
      countryName: json['country_name'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? false,
      supportedSides: KyvshieldDocumentSides.fromJson(
        json['supported_sides'] as Map<String, dynamic>? ?? {},
      ),
      physicalCharacteristics: json['physical_characteristics'] != null
          ? PhysicalCharacteristics.fromJson(json['physical_characteristics'] as Map<String, dynamic>)
          : null,
    );
  }

  bool get hasRecto => supportedSides.hasRecto;
  bool get hasVerso => supportedSides.hasVerso;

  @override
  String toString() => '$docType ($name)';
}

// ═════════════════════════════════════════════════════════════════════════════
// Enums
// ═════════════════════════════════════════════════════════════════════════════

/// Capture step types for KYC flow
enum CaptureStep {
  /// Face liveness verification (selfie)
  selfie,

  /// Document front side
  recto,

  /// Document back side
  verso,
}

/// Challenge mode for liveness verification (security level)
enum ChallengeMode {
  /// Single challenge (e.g., tilt_left only) - Fastest
  minimal,

  /// 2-3 challenges - Balanced security/UX (default)
  standard,

  /// 4-5 challenges - Maximum security
  strict,
}

/// Display mode for selfie screen (UI layout)
enum SelfieDisplayMode {
  /// Standard layout: challenge animation below camera (default)
  /// Camera takes ~75% of screen, challenge section below
  standard,

  /// Compact layout: challenge overlaid on camera, progress bar at bottom
  /// Camera takes more space, challenge shown as overlay at bottom of camera
  compact,

  /// Immersive layout: full-screen camera with all elements overlaid
  /// Maximum camera space, header and challenge as transparent overlays
  immersive,

  /// Neon HUD layout: futuristic dark theme with neon glow borders,
  /// scanlines, monospace text, and particle effects
  neonHud,
}

/// Display mode for document capture screen (UI layout)
enum DocumentDisplayMode {
  /// Standard layout: document frame centered, instructions below (default)
  /// White background, document preview area, instructions in separate section
  standard,

  /// Compact layout: larger document frame, instructions overlaid
  /// Document preview takes more space, instructions shown as overlay
  compact,

  /// Immersive layout: full-screen camera with blur around document frame
  /// Status bar transparent, floating instruction box at bottom
  immersive,

  /// Neon HUD layout: futuristic dark theme with neon glow borders,
  /// scanlines, monospace text, and particle effects
  neonHud,
}

/// How many times to play the challenge audio instruction
enum ChallengeAudioRepeat {
  /// Play once
  once,
  /// Play twice with pause between
  twice,
  /// Play three times with pause between
  thrice;

  int get count {
    switch (this) {
      case ChallengeAudioRepeat.once: return 1;
      case ChallengeAudioRepeat.twice: return 2;
      case ChallengeAudioRepeat.thrice: return 3;
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Configuration classes
// ═════════════════════════════════════════════════════════════════════════════

/// Configuration for face verification
/// NOTE: Backend uses InsightFace buffalo_l with threshold from Elasticsearch
class FaceVerificationConfig {
  /// Whether face verification is enabled
  final bool enabled;

  const FaceVerificationConfig({
    this.enabled = true,
  });

  /// Sends empty map - backend handles all config from Elasticsearch
  Map<String, String> toFormData() => {};
}

/// Configuration for CIN analysis (recto and verso)
/// NOTE: LLM handles all detection - config is in Elasticsearch
class CINAnalysisConfig {
  /// Debug options
  final bool debugSteps;

  const CINAnalysisConfig({
    this.debugSteps = false,
  });

  /// Convert to form data map
  Map<String, String> toFormData() {
    final map = <String, String>{};
    if (debugSteps) map['debug_steps'] = 'true';
    return map;
  }
}

/// Theme configuration for customizing SDK colors
///
/// Pass to [KyvshieldConfig] to override default colors.
/// Only set the colors you want to change - others use defaults.
class KyvshieldThemeConfig {
  /// Primary brand color (default: orange #EF8352)
  final Color? primaryColor;

  /// Success color (default: green #10B981)
  final Color? successColor;

  /// Warning color (default: yellow #F59E0B)
  final Color? warningColor;

  /// Error color (default: red #EF4444)
  final Color? errorColor;

  /// Theme brightness: light (default) or dark
  /// Use Brightness.light for white backgrounds, Brightness.dark for dark backgrounds
  final Brightness? brightness;

  const KyvshieldThemeConfig({
    this.primaryColor,
    this.successColor,
    this.warningColor,
    this.errorColor,
    this.brightness,
  });

  /// Blue theme preset
  static const KyvshieldThemeConfig blue = KyvshieldThemeConfig(
    primaryColor: Color(0xFF3B82F6),
  );

  /// Green theme preset
  static const KyvshieldThemeConfig green = KyvshieldThemeConfig(
    primaryColor: Color(0xFF10B981),
  );

  /// Purple theme preset
  static const KyvshieldThemeConfig purple = KyvshieldThemeConfig(
    primaryColor: Color(0xFF8B5CF6),
  );

  /// Kratos theme preset - Corporate blue (#00377D)
  /// Deep blue professional look
  static const KyvshieldThemeConfig kratos = KyvshieldThemeConfig(
    primaryColor: Color(0xFF00377D),
  );

  /// Luna theme preset - Golden yellow (#FFD100)
  /// Bright and energetic look
  static const KyvshieldThemeConfig luna = KyvshieldThemeConfig(
    primaryColor: Color(0xFFFFD100),
  );

  /// Convert to a CSS hex string, e.g. `"#3B82F6"`.
  String? get hexString {
    if (primaryColor == null) return null;
    final v = primaryColor!.value & 0xFFFFFF;
    return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}

/// Logo configuration
class KyvshieldLogoConfig {
  final String? assetPath;
  final String? url;
  final bool useDefault;

  const KyvshieldLogoConfig({
    this.assetPath,
    this.url,
    this.useDefault = true,
  });

  const KyvshieldLogoConfig.asset(String path)
      : assetPath = path,
        url = null,
        useDefault = false;

  const KyvshieldLogoConfig.network(String logoUrl)
      : assetPath = null,
        url = logoUrl,
        useDefault = false;

  const KyvshieldLogoConfig.none()
      : assetPath = null,
        url = null,
        useDefault = false;
}

// ═════════════════════════════════════════════════════════════════════════════
// Main SDK config
// ═════════════════════════════════════════════════════════════════════════════

/// Main SDK configuration
class KyvshieldConfig {
  /// API base URL (required)
  final String baseUrl;

  /// API key for authentication (required)
  final String apiKey;

  /// API version (default: 'v1')
  final String apiVersion;

  /// Client ID for tracking (optional)
  final String? clientId;

  /// Custom headers to pass with requests
  final Map<String, String> headers;

  /// Config for face verification (optional overrides)
  final FaceVerificationConfig faceVerification;

  /// Config for recto analysis
  final CINAnalysisConfig recto;

  /// Config for verso analysis
  final CINAnalysisConfig verso;

  /// HTTP request timeout in seconds (not session timeout — session timeout comes from backend)
  final int timeoutSeconds;

  /// Theme configuration (optional color overrides)
  final KyvshieldThemeConfig? theme;

  /// Logo configuration
  final KyvshieldLogoConfig logo;

  /// Whether to accept REVIEW status as valid
  final bool acceptReviewStatus;

  /// Enable detailed logging for debugging
  final bool enableLog;

  const KyvshieldConfig({
    required this.baseUrl,
    required this.apiKey,
    this.apiVersion = 'v1',
    this.clientId,
    this.headers = const {},
    this.faceVerification = const FaceVerificationConfig(),
    this.recto = const CINAnalysisConfig(),
    this.verso = const CINAnalysisConfig(),
    this.timeoutSeconds = 60,
    this.theme,
    this.logo = const KyvshieldLogoConfig(),
    this.acceptReviewStatus = false,
    this.enableLog = false,
  });

  /// Get the versioned API base path (e.g., "http://host:port/api/v1")
  String get apiBasePath => '$baseUrl/api/$apiVersion';

}

// ═════════════════════════════════════════════════════════════════════════════
// Flow config
// ═════════════════════════════════════════════════════════════════════════════

/// Flow configuration - which steps to include + UI options
/// Works for ALL countries and ALL document types
class KyvshieldFlowConfig {
  /// Capture steps in order
  /// Example: [CaptureStep.selfie, CaptureStep.recto, CaptureStep.verso]
  final List<CaptureStep> steps;

  /// Document type target (e.g., "SN-CIN", "SN-PASSPORT", "ML-CIN")
  /// Backend loads specs from Elasticsearch doc_info_config
  /// If null → automatic detection by Claude
  final KyvshieldDocument? target;

  /// Pass-through identifier for webhook correlation
  /// Use this to pass your user_id, transaction_id, or any reference
  /// that helps you correlate KYC sessions with your system.
  /// This value is NOT validated by KyvShield - it's stored and
  /// returned in all webhooks exactly as provided.
  final String? kycIdentifier;

  /// Default challenge mode (used if step not in stepChallengeModes)
  /// - minimal: Single challenge (fastest)
  /// - standard: 2-3 challenges (default, balanced)
  /// - strict: 4-5 challenges (highest security)
  final ChallengeMode challengeMode;

  /// Per-step challenge modes (overrides default challengeMode)
  /// Example: {CaptureStep.selfie: ChallengeMode.minimal, CaptureStep.recto: ChallengeMode.strict}
  final Map<CaptureStep, ChallengeMode> stepChallengeModes;

  /// Display mode for selfie screen (UI layout)
  /// - standard: Challenge below camera (default)
  /// - compact: Challenge overlaid on camera
  /// - immersive: Full-screen camera with overlays
  final SelfieDisplayMode selfieDisplayMode;

  /// Display mode for document capture screen (UI layout)
  /// - standard: Document frame centered, instructions below (default)
  /// - compact: Larger document frame, instructions overlaid
  /// - immersive: Full-screen with blur around document frame
  final DocumentDisplayMode documentDisplayMode;

  /// Require face match (selfie vs document photo)
  /// Only applies if steps contains both selfie and recto
  /// NOTE: Technical config (ONNX model, threshold) managed backend-side
  final bool requireFaceMatch;

  /// Require AML (Anti-Money Laundering) sanctions screening
  final bool requireAml;

  /// Show intro page explaining the verification steps
  final bool showIntroPage;

  /// Show instruction pages before each capture step
  final bool showInstructionPages;

  /// Show result page at the end with verification summary
  final bool showResultPage;

  /// Show success animation after each step completes
  /// If true: displays success screen before moving to next step
  /// If false: immediately moves to next step after validation
  final bool showSuccessPerStep;

  /// Language code for UI strings ('fr', 'en', 'wo')
  final String language;

  /// Play audio instructions for each challenge (e.g., "Centrez votre visage")
  /// Audio files must be in assets/challenges/{challenge_type}_{language}.mp3
  final bool playChallengeAudio;

  /// Pause duration between audio repetitions
  /// Only used when maxChallengeAudioPlay > 1
  final Duration pauseBetweenAudioPlay;

  /// How many times to play the challenge audio instruction
  final ChallengeAudioRepeat maxChallengeAudioPlay;

  const KyvshieldFlowConfig({
    this.steps = const [CaptureStep.selfie, CaptureStep.recto, CaptureStep.verso],
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.stepChallengeModes = const {},
    this.selfieDisplayMode = SelfieDisplayMode.standard,
    this.documentDisplayMode = DocumentDisplayMode.standard,
    this.requireFaceMatch = true,
    this.requireAml = false,
    this.showIntroPage = true,
    this.showInstructionPages = true,
    this.showResultPage = true,
    this.showSuccessPerStep = true,
    this.language = 'fr',
    this.playChallengeAudio = false,
    this.pauseBetweenAudioPlay = const Duration(seconds: 1),
    this.maxChallengeAudioPlay = ChallengeAudioRepeat.once,
  });

  /// Get challenge mode for a specific step
  /// Returns stepChallengeModes[step] if set, otherwise default challengeMode
  ChallengeMode getChallengeModeForStep(CaptureStep step) {
    return stepChallengeModes[step] ?? challengeMode;
  }

  /// Selfie only (identity verification without document)
  const KyvshieldFlowConfig.selfieOnly({
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.selfieDisplayMode = SelfieDisplayMode.standard,
    this.showSuccessPerStep = true,
    this.language = 'fr',
  })  : steps = const [CaptureStep.selfie],
        stepChallengeModes = const {},
        documentDisplayMode = DocumentDisplayMode.standard,
        requireFaceMatch = false,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Recto only (no selfie or verso)
  const KyvshieldFlowConfig.rectoOnly({
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.documentDisplayMode = DocumentDisplayMode.standard,
    this.showSuccessPerStep = true,
    this.language = 'fr',
  })  : steps = const [CaptureStep.recto],
        stepChallengeModes = const {},
        selfieDisplayMode = SelfieDisplayMode.standard,
        requireFaceMatch = false,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Document only (recto + verso, no selfie)
  const KyvshieldFlowConfig.documentOnly({
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.documentDisplayMode = DocumentDisplayMode.standard,
    this.showSuccessPerStep = true,
    this.language = 'fr',
  })  : steps = const [CaptureStep.recto, CaptureStep.verso],
        stepChallengeModes = const {},
        selfieDisplayMode = SelfieDisplayMode.standard,
        requireFaceMatch = false,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Selfie + Recto (no verso) - Recommended flow
  const KyvshieldFlowConfig.standard({
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.selfieDisplayMode = SelfieDisplayMode.standard,
    this.documentDisplayMode = DocumentDisplayMode.standard,
    this.showSuccessPerStep = true,
    this.language = 'fr',
  })  : steps = const [CaptureStep.selfie, CaptureStep.recto],
        stepChallengeModes = const {},
        requireFaceMatch = true,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Full flow (selfie + recto + verso + face match)
  const KyvshieldFlowConfig.full({
    this.target,
    this.kycIdentifier,
    this.challengeMode = ChallengeMode.standard,
    this.selfieDisplayMode = SelfieDisplayMode.standard,
    this.documentDisplayMode = DocumentDisplayMode.standard,
    this.showSuccessPerStep = true,
    this.language = 'fr',
  })  : steps = const [CaptureStep.selfie, CaptureStep.recto, CaptureStep.verso],
        stepChallengeModes = const {},
        requireFaceMatch = true,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Quick flow (selfie + recto, no UI pages, minimal challenges)
  const KyvshieldFlowConfig.quick({this.target, this.kycIdentifier, this.language = 'fr'})
      : steps = const [CaptureStep.selfie, CaptureStep.recto],
        challengeMode = ChallengeMode.minimal,
        stepChallengeModes = const {},
        selfieDisplayMode = SelfieDisplayMode.compact,
        documentDisplayMode = DocumentDisplayMode.compact,
        requireFaceMatch = true,
        requireAml = false,
        showIntroPage = false,
        showInstructionPages = false,
        showResultPage = false,
        showSuccessPerStep = false,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Minimal flow: full capture, no UI pages, minimal challenges
  const KyvshieldFlowConfig.minimal({this.target, this.kycIdentifier, this.language = 'fr'})
      : steps = const [CaptureStep.selfie, CaptureStep.recto, CaptureStep.verso],
        challengeMode = ChallengeMode.minimal,
        stepChallengeModes = const {},
        selfieDisplayMode = SelfieDisplayMode.compact,
        documentDisplayMode = DocumentDisplayMode.compact,
        requireFaceMatch = true,
        requireAml = false,
        showIntroPage = false,
        showInstructionPages = false,
        showResultPage = false,
        showSuccessPerStep = false,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  /// Strict flow: full capture, maximum security challenges
  const KyvshieldFlowConfig.strict({this.target, this.kycIdentifier, this.language = 'fr'})
      : steps = const [CaptureStep.selfie, CaptureStep.recto, CaptureStep.verso],
        challengeMode = ChallengeMode.strict,
        stepChallengeModes = const {},
        selfieDisplayMode = SelfieDisplayMode.standard,
        documentDisplayMode = DocumentDisplayMode.standard,
        requireFaceMatch = true,
        requireAml = false,
        showIntroPage = true,
        showInstructionPages = true,
        showResultPage = true,
        showSuccessPerStep = true,
        playChallengeAudio = false,
        pauseBetweenAudioPlay = const Duration(seconds: 1),
        maxChallengeAudioPlay = ChallengeAudioRepeat.once;

  // ═══════════════════════════════════════════════════════════════
  // Helper getters
  // ═══════════════════════════════════════════════════════════════

  /// Whether the flow includes selfie capture
  bool get hasSelfie => steps.contains(CaptureStep.selfie);

  /// Whether the flow includes recto capture
  bool get hasRecto => steps.contains(CaptureStep.recto);

  /// Whether the flow includes verso capture
  bool get hasVerso => steps.contains(CaptureStep.verso);

  /// Whether face match is possible (selfie + document)
  bool get canMatchFace => hasSelfie && (hasRecto || hasVerso);

  /// Default challenge mode as string for backend API
  String get challengeModeString => challengeMode.name;

  /// Get all step challenge modes as map for backend API
  /// Returns: {"selfie": "minimal", "recto": "strict", "verso": "standard"}
  Map<String, String> get stepChallengeModesMap {
    final map = <String, String>{};
    for (final step in steps) {
      map[step.name] = getChallengeModeForStep(step).name;
    }
    return map;
  }

  /// Serialise [steps] to a JSON-compatible list of strings.
  List<String> get stepsAsStrings => steps.map((s) => s.name).toList();
}
