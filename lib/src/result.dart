import 'dart:convert';
import 'dart:typed_data';

// ─────────────────────────────────────────────────────────────────────────────
// Byte-array helper
// ─────────────────────────────────────────────────────────────────────────────

/// Parse bytes that may arrive as:
///  - base64 String
///  - JSON array of ints  `[255, 216, ...]`
///  - Uint8Array serialised by JSON.stringify  `{"0":255,"1":216,...}`
Uint8List? _parseBytes(dynamic data) {
  if (data == null) return null;
  if (data is Uint8List) return data;
  if (data is String && data.isNotEmpty) return base64Decode(data);
  if (data is List) return Uint8List.fromList(data.cast<int>());
  if (data is Map) {
    final sorted = data.entries.toList()
      ..sort((a, b) => int.parse(a.key.toString())
          .compareTo(int.parse(b.key.toString())));
    return Uint8List.fromList(
        sorted.map((e) => (e.value as num).toInt()).toList());
  }
  return null;
}

// ─────────────────────────────────────────────────────────────────────────────
// Verification status
// ─────────────────────────────────────────────────────────────────────────────

/// Outcome of a single verification step or the overall KYC session.
enum VerificationStatus {
  pass,
  review,
  reject,
  error;

  /// Parse a status string from the API (case-insensitive).
  static VerificationStatus fromString(String? s) {
    switch ((s ?? '').toUpperCase()) {
      case 'PASS':
        return VerificationStatus.pass;
      case 'REVIEW':
        return VerificationStatus.review;
      case 'REJECT':
        return VerificationStatus.reject;
      default:
        return VerificationStatus.error;
    }
  }

  String get label => name.toUpperCase();
  bool get isSuccess => this == VerificationStatus.pass;
  bool get isReview => this == VerificationStatus.review;
  bool get isRejected => this == VerificationStatus.reject;
}

// ─────────────────────────────────────────────────────────────────────────────
// ExtractedPhoto
// ─────────────────────────────────────────────────────────────────────────────

/// Extracted photo from document (face photo).
class ExtractedPhoto {
  final Uint8List imageBytes;
  final double confidence;
  final int width;
  final int height;
  final List<double> bbox;
  final double area;

  const ExtractedPhoto({
    required this.imageBytes,
    required this.confidence,
    required this.width,
    required this.height,
    this.bbox = const [],
    this.area = 0,
  });

  factory ExtractedPhoto.fromJson(Map<String, dynamic> json) {
    return ExtractedPhoto(
      imageBytes: _parseBytes(json['imageBytes'] ?? json['image']) ?? Uint8List(0),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      bbox: (json['bbox'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          [],
      area: (json['area'] as num?)?.toDouble() ?? 0.0,
    );
  }

  String toBase64() => base64Encode(imageBytes);

  /// Backwards compatibility getter (returns base64 string).
  String get image => toBase64();
}

// ─────────────────────────────────────────────────────────────────────────────
// ExtractedField
// ─────────────────────────────────────────────────────────────────────────────

/// A single extracted field with generic key, document-specific key, label and value.
/// This allows dynamic field display without hardcoding field names.
class ExtractedField {
  /// Generic key (e.g., "document_id", "first_name", "birth_region").
  final String key;

  /// Document-specific key (e.g., "numero_carte", "prenoms", "birth_region").
  final String documentKey;

  /// Localized label for display (e.g., "N° de la carte d'identité").
  final String label;

  /// The extracted value.
  final dynamic value;

  /// Display priority (lower = show first, higher = show later).
  final int displayPriority;

  /// Icon name for display (e.g., "credit_card", "user", "calendar").
  /// Maps to the app's icon library (e.g., Lucide Icons).
  final String? icon;

  const ExtractedField({
    required this.key,
    required this.documentKey,
    required this.label,
    required this.value,
    this.displayPriority = 999,
    this.icon,
  });

  factory ExtractedField.fromJson(Map<String, dynamic> json) {
    return ExtractedField(
      key: json['key'] as String? ?? '',
      documentKey:
          json['documentKey'] as String? ?? json['document_key'] as String? ?? json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      value: json['value'],
      displayPriority: ((json['displayPriority'] ?? json['display_priority']) as num?)?.toInt() ?? 999,
      icon: json['icon'] as String?,
    );
  }

  /// Get value as String (converts non-string values).
  /// Handles arrays (joins with ", ") and maps (formats as key: value pairs).
  String? get stringValue {
    if (value == null) return null;
    if (value is String) return value;
    if (value is List) {
      return (value as List).map((e) => e?.toString() ?? '').join(', ');
    }
    if (value is Map) {
      final map = value as Map;
      return map.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    }
    return value.toString();
  }

  /// Check if value is a list/array.
  bool get isArray => value is List;

  /// Check if value is a map/object.
  bool get isMap => value is Map;

  /// Get value as list (returns empty list if not a list).
  List<dynamic> get listValue => value is List ? value as List : [];

  /// Get value as map (returns empty map if not a map).
  Map<String, dynamic> get mapValue =>
      value is Map ? Map<String, dynamic>.from(value as Map) : {};

  @override
  String toString() => 'ExtractedField($key: $value)';
}

// ─────────────────────────────────────────────────────────────────────────────
// DocumentData
// ─────────────────────────────────────────────────────────────────────────────

/// Extracted document data (OCR).
/// Uses a dynamic list of ExtractedField - SDK just loops and displays.
class DocumentData {
  /// All extracted fields sorted by display_priority.
  final List<ExtractedField> fields;

  /// Document type (e.g., "SN-CIN").
  final String? documentType;

  /// Document category (e.g., "identity_card", "passport").
  final String? documentCategory;

  /// Document category label (localized).
  final String? documentCategoryLabel;

  const DocumentData({
    this.fields = const [],
    this.documentType,
    this.documentCategory,
    this.documentCategoryLabel,
  });

  /// Get fields sorted by display priority (lower = first).
  List<ExtractedField> get sortedFields {
    final sorted = List<ExtractedField>.from(fields);
    sorted.sort((a, b) => a.displayPriority.compareTo(b.displayPriority));
    return sorted;
  }

  /// Get field by key (generic or document key).
  ExtractedField? getField(String key) {
    return fields.cast<ExtractedField?>().firstWhere(
          (f) => f?.key == key || f?.documentKey == key,
          orElse: () => null,
        );
  }

  /// Get field value by key.
  String? getValue(String key) => getField(key)?.stringValue;

  /// Create DocumentData directly from a list of ExtractedField.
  factory DocumentData.fromFields(List<ExtractedField> fields) {
    return DocumentData(fields: fields);
  }

  factory DocumentData.fromJson(Map<String, dynamic> json) {
    // JS SDK sends { fields: [...], documentType, ... }
    // Native SDK may send { extraction: [...], document_type, ... }
    final fieldsList = json['fields'] ?? json['extraction'];

    if (fieldsList is List) {
      return DocumentData(
        fields: fieldsList
            .map((e) => ExtractedField.fromJson(e as Map<String, dynamic>))
            .toList(),
        documentType: json['documentType'] as String? ?? json['document_type'] as String?,
        documentCategory: json['documentCategory'] as String? ?? json['document_category'] as String?,
        documentCategoryLabel: json['documentCategoryLabel'] as String? ?? json['document_category_label'] as String?,
      );
    }

    // Legacy format: extraction as Map<String, String>.
    final extraction = json['extraction'] as Map<String, dynamic>? ?? json;

    // Convert legacy format to ExtractedField list.
    final fields = <ExtractedField>[];
    var priority = 1;
    extraction.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        fields.add(ExtractedField(
          key: key,
          documentKey: key,
          label: key,
          value: value,
          displayPriority: priority++,
        ));
      }
    });

    return DocumentData(
      fields: fields,
      documentType: json['documentType'] as String? ?? json['document_type'] as String?,
      documentCategory: json['documentCategory'] as String? ?? json['document_category'] as String?,
      documentCategoryLabel: json['documentCategoryLabel'] as String? ?? json['document_category_label'] as String?,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FaceMatch
// ─────────────────────────────────────────────────────────────────────────────

/// Individual face match result from comparison.
class FaceMatch {
  final int faceIndex;
  final List<double> boundingBox;
  final double detectionConfidence;
  final double similarityScore;
  final bool isMatch;
  final String confidenceLevel;

  const FaceMatch({
    required this.faceIndex,
    required this.boundingBox,
    required this.detectionConfidence,
    required this.similarityScore,
    required this.isMatch,
    required this.confidenceLevel,
  });

  factory FaceMatch.fromJson(Map<String, dynamic> json) {
    return FaceMatch(
      faceIndex: ((json['faceIndex'] ?? json['face_index']) as num?)?.toInt() ?? 0,
      boundingBox: (json['boundingBox'] as List<dynamic>? ??
              json['bounding_box'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          [],
      detectionConfidence:
          ((json['detectionConfidence'] ?? json['detection_confidence']) as num?)?.toDouble() ?? 0.0,
      similarityScore:
          ((json['similarityScore'] ?? json['similarity_score']) as num?)?.toDouble() ?? 0.0,
      isMatch: (json['isMatch'] ?? json['is_match']) as bool? ?? false,
      confidenceLevel: (json['confidenceLevel'] ?? json['confidence_level']) as String? ?? 'LOW',
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FaceResult
// ─────────────────────────────────────────────────────────────────────────────

/// Face verification result (selfie vs document photo).
class FaceResult {
  final bool success;
  final bool isMatch;
  final double similarityScore;
  final double threshold;
  final String confidenceLevel;

  // Target face (document/CIN photo)
  final bool targetFaceDetected;
  final double targetFaceConfidence;

  // Source faces (selfie - may contain multiple faces)
  final int sourceFacesCount;
  final List<FaceMatch> matches;
  final FaceMatch? bestMatch;

  // Model info
  final String detectionModel;
  final String recognitionModel;
  final int processingTimeMs;

  // Legacy fields for backwards compatibility
  final bool cinFaceDetected;
  final bool selfieFaceDetected;

  const FaceResult({
    this.success = false,
    required this.isMatch,
    required this.similarityScore,
    required this.threshold,
    this.confidenceLevel = 'LOW',
    this.targetFaceDetected = false,
    this.targetFaceConfidence = 0.0,
    this.sourceFacesCount = 0,
    this.matches = const [],
    this.bestMatch,
    this.detectionModel = 'scrfd_10g',
    this.recognitionModel = 'buffalo_l',
    this.processingTimeMs = 0,
    this.cinFaceDetected = false,
    this.selfieFaceDetected = false,
  });

  factory FaceResult.fromJson(Map<String, dynamic> json) {
    // Parse matches array.
    final matchesList = (json['matches'] as List<dynamic>?)
            ?.map((m) => FaceMatch.fromJson(m as Map<String, dynamic>))
            .toList() ??
        [];

    // Parse best match (camelCase first, snake_case fallback).
    FaceMatch? bestMatch;
    final bestMatchData = json['bestMatch'] ?? json['best_match'];
    if (bestMatchData != null) {
      bestMatch =
          FaceMatch.fromJson(bestMatchData as Map<String, dynamic>);
    }

    // Get confidence level (camelCase first, snake_case fallback).
    String confidenceLevel =
        (json['confidenceLevel'] ?? json['confidence_level']) as String? ?? '';
    if (confidenceLevel.isEmpty && bestMatch != null) {
      confidenceLevel = bestMatch.confidenceLevel;
    }
    if (confidenceLevel.isEmpty) {
      final score =
          ((json['similarityScore'] ?? json['similarity_score']) as num?)?.toDouble() ?? 0.0;
      if (score >= 90) {
        confidenceLevel = 'VERY_HIGH';
      } else if (score >= 70) {
        confidenceLevel = 'HIGH';
      } else if (score >= 50) {
        confidenceLevel = 'MEDIUM';
      } else {
        confidenceLevel = 'LOW';
      }
    }

    final targetDetected =
        (json['targetFaceDetected'] ?? json['target_face_detected']) as bool? ?? false;
    final srcCount =
        ((json['sourceFacesCount'] ?? json['source_faces_count']) as num?)?.toInt() ?? 0;

    return FaceResult(
      success: json['success'] as bool? ?? false,
      isMatch: (json['isMatch'] ?? json['is_match']) as bool? ?? bestMatch?.isMatch ?? false,
      similarityScore:
          ((json['similarityScore'] ?? json['similarity_score']) as num?)?.toDouble() ??
              bestMatch?.similarityScore ??
              0.0,
      threshold: (json['threshold'] as num?)?.toDouble() ?? 0.5,
      confidenceLevel: confidenceLevel,
      targetFaceDetected: targetDetected,
      targetFaceConfidence:
          ((json['targetFaceConfidence'] ?? json['target_face_confidence']) as num?)?.toDouble() ?? 0.0,
      sourceFacesCount: srcCount,
      matches: matchesList,
      bestMatch: bestMatch,
      detectionModel:
          (json['detectionModel'] ?? json['detection_model']) as String? ?? 'scrfd_10g',
      recognitionModel:
          (json['recognitionModel'] ?? json['recognition_model']) as String? ?? 'buffalo_l',
      processingTimeMs:
          ((json['processingTimeMs'] ?? json['processing_time_ms']) as num?)?.toInt() ?? 0,
      // Legacy fields - map from new structure.
      cinFaceDetected: targetDetected ||
          ((json['cinFaceDetected'] ?? json['cin_face_detected']) as bool? ?? false),
      selfieFaceDetected: srcCount > 0 ||
          ((json['selfieFaceDetected'] ?? json['selfie_face_detected']) as bool? ?? false),
    );
  }

  // Backwards compatibility getters.
  double get cinFaceConfidence => targetFaceConfidence > 0
      ? targetFaceConfidence
      : (cinFaceDetected ? 1.0 : 0.0);
  double get selfieFaceConfidence =>
      bestMatch?.detectionConfidence ?? (selfieFaceDetected ? 1.0 : 0.0);
}

// ─────────────────────────────────────────────────────────────────────────────
// SelfieResult
// ─────────────────────────────────────────────────────────────────────────────

/// Selfie liveness result.
class SelfieResult {
  final bool success;
  final bool isLive;
  final double confidence;
  final VerificationStatus status;
  final Uint8List? capturedImage;
  final List<String> userMessages;
  final List<String> observations;
  final List<String> spoofingIndicators;
  final int challengesPassed;
  final int challengesTotal;
  final int processingTimeMs;

  const SelfieResult({
    required this.success,
    required this.isLive,
    required this.confidence,
    required this.status,
    this.capturedImage,
    this.userMessages = const [],
    this.observations = const [],
    this.spoofingIndicators = const [],
    this.challengesPassed = 0,
    this.challengesTotal = 0,
    this.processingTimeMs = 0,
  });

  factory SelfieResult.fromJson(Map<String, dynamic> json) {
    return SelfieResult(
      success: json['success'] as bool? ?? false,
      isLive: (json['isLive'] ?? json['is_live']) as bool? ?? false,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      status: VerificationStatus.fromString(json['status'] as String?),
      capturedImage: _parseBytes(json['capturedImage'] ?? json['captured_image']),
      userMessages:
          ((json['userMessages'] ?? json['user_messages']) as List<dynamic>?)?.cast<String>() ?? [],
      observations:
          (json['observations'] as List<dynamic>?)?.cast<String>() ?? [],
      spoofingIndicators:
          ((json['spoofingIndicators'] ?? json['spoofing_indicators']) as List<dynamic>?)?.cast<String>() ?? [],
      challengesPassed: ((json['challengesPassed'] ?? json['challenges_passed']) as num?)?.toInt() ?? 0,
      challengesTotal: ((json['challengesTotal'] ?? json['challenges_total']) as num?)?.toInt() ?? 0,
      processingTimeMs: ((json['processingTimeMs'] ?? json['processing_time_ms']) as num?)?.toInt() ?? 0,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FraudAnalysis
// ─────────────────────────────────────────────────────────────────────────────

/// Fraud analysis result (for backwards compatibility).
class FraudAnalysis {
  final double score;
  final String status;
  final List<String> indicators;
  final bool isLive;

  const FraudAnalysis({
    required this.score,
    required this.status,
    required this.indicators,
    required this.isLive,
  });

  /// Component scores (placeholder for backwards compatibility).
  Map<String, double> get componentScores => {
        'overall': score,
        'liveness': isLive ? 1.0 : 0.0,
      };
}

// ─────────────────────────────────────────────────────────────────────────────
// DocumentResult
// ─────────────────────────────────────────────────────────────────────────────

/// Document analysis result (recto or verso).
class DocumentResult {
  final bool success;
  final bool isLive;
  final double score;
  final String confidenceLevel;
  final VerificationStatus status;
  final Uint8List? alignedDocument;
  final DocumentData? extraction;
  final List<ExtractedPhoto> extractedPhotos;
  final FaceResult? faceVerification;
  final List<String> userMessages;
  final List<String> fraudIndicators;
  final int processingTimeMs;

  const DocumentResult({
    required this.success,
    required this.isLive,
    required this.score,
    required this.confidenceLevel,
    required this.status,
    this.alignedDocument,
    this.extraction,
    this.extractedPhotos = const [],
    this.faceVerification,
    this.userMessages = const [],
    this.fraudIndicators = const [],
    this.processingTimeMs = 0,
  });

  factory DocumentResult.fromJson(Map<String, dynamic> json) {
    final extractionData = json['extraction'] as Map<String, dynamic>?;
    final photosData = (json['extractedPhotos'] ?? json['extracted_photos']) as List<dynamic>?;
    final faceData = (json['faceVerification'] ?? json['face_verification']) as Map<String, dynamic>?;

    return DocumentResult(
      success: json['success'] as bool? ?? false,
      isLive: (json['isLive'] ?? json['is_live']) as bool? ?? false,
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      confidenceLevel: (json['confidenceLevel'] ?? json['confidence']) as String? ?? 'LOW',
      status: VerificationStatus.fromString(json['status'] as String?),
      alignedDocument: _parseBytes(json['alignedDocument'] ?? json['aligned_document']),
      extraction: extractionData != null
          ? DocumentData.fromJson(extractionData)
          : null,
      extractedPhotos: photosData
              ?.map((e) =>
                  ExtractedPhoto.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      faceVerification:
          faceData != null ? FaceResult.fromJson(faceData) : null,
      userMessages:
          ((json['userMessages'] ?? json['user_messages']) as List<dynamic>?)?.cast<String>() ?? [],
      fraudIndicators:
          ((json['fraudIndicators'] ?? json['fraud_indicators']) as List<dynamic>?)?.cast<String>() ??
              [],
      processingTimeMs: ((json['processingTimeMs'] ?? json['processing_time_ms']) as num?)?.toInt() ?? 0,
    );
  }

  bool get isPass => status == VerificationStatus.pass;
  bool get isReview => status == VerificationStatus.review;
  bool get isRejected => status == VerificationStatus.reject;
  ExtractedPhoto? get mainPhoto =>
      extractedPhotos.isNotEmpty ? extractedPhotos.first : null;
  bool get hasFaceMatch => faceVerification?.isMatch ?? false;

  /// Fraud analysis summary (for backwards compatibility).
  FraudAnalysis get fraudAnalysis => FraudAnalysis(
        score: score,
        status: status.label,
        indicators: fraudIndicators,
        isLive: isLive,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// AMLMatch
// ─────────────────────────────────────────────────────────────────────────────

/// A single AML screening match entry.
class AMLMatch {
  final String entityId;
  final String name;
  final double score;
  final List<String> datasets;
  final List<String> topics;

  const AMLMatch({
    required this.entityId,
    required this.name,
    required this.score,
    this.datasets = const [],
    this.topics = const [],
  });

  factory AMLMatch.fromJson(Map<String, dynamic> json) {
    return AMLMatch(
      entityId: json['entity_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      datasets: (json['datasets'] as List<dynamic>?)?.cast<String>() ?? [],
      topics: (json['topics'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AMLScreening
// ─────────────────────────────────────────────────────────────────────────────

/// AML/sanctions screening result.
class AMLScreening {
  final bool performed;
  final String status;
  final String riskLevel;
  final int totalMatches;
  final List<AMLMatch> matches;
  final String? screenedAt;
  final int durationMs;

  const AMLScreening({
    required this.performed,
    required this.status,
    required this.riskLevel,
    this.totalMatches = 0,
    this.matches = const [],
    this.screenedAt,
    this.durationMs = 0,
  });

  bool get isClear => status == 'clear';
  bool get hasMatches => status == 'match' && totalMatches > 0;

  factory AMLScreening.fromJson(Map<String, dynamic> json) {
    return AMLScreening(
      performed: json['performed'] as bool? ?? false,
      status: json['status'] as String? ?? 'disabled',
      riskLevel: (json['riskLevel'] ?? json['risk_level']) as String? ?? 'low',
      totalMatches: ((json['totalMatches'] ?? json['total_matches']) as num?)?.toInt() ?? 0,
      matches: (json['matches'] as List<dynamic>?)
              ?.map((m) => AMLMatch.fromJson(m as Map<String, dynamic>))
              .toList() ??
          [],
      screenedAt: (json['screenedAt'] ?? json['screened_at']) as String?,
      durationMs: ((json['durationMs'] ?? json['duration_ms']) as num?)?.toInt() ?? 0,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// KYCResult
// ─────────────────────────────────────────────────────────────────────────────

/// Complete KYC result.
class KYCResult {
  final bool success;
  final VerificationStatus overallStatus;
  final String? sessionId;
  final SelfieResult? selfieResult;
  final DocumentResult? rectoResult;
  final DocumentResult? versoResult;
  final AMLScreening? amlScreening;
  final String? rejectionReason;
  final String? rejectionMessage;
  final List<String> fraudIndicators;
  final int totalProcessingTimeMs;
  final String? errorMessage;
  final String? errorCode;

  const KYCResult({
    required this.success,
    required this.overallStatus,
    this.sessionId,
    this.selfieResult,
    this.rectoResult,
    this.versoResult,
    this.amlScreening,
    this.rejectionReason,
    this.rejectionMessage,
    this.fraudIndicators = const [],
    this.totalProcessingTimeMs = 0,
    this.errorMessage,
    this.errorCode,
  });

  /// Get any extracted field by key from recto or verso.
  String? getExtractedValue(String key) =>
      rectoResult?.extraction?.getValue(key) ??
      versoResult?.extraction?.getValue(key);

  /// Main extracted photo from recto.
  ExtractedPhoto? get mainPhoto =>
      rectoResult?.mainPhoto ?? versoResult?.mainPhoto;

  /// Face match from recto (primary).
  bool? get faceMatches =>
      rectoResult?.faceVerification?.isMatch ??
      versoResult?.faceVerification?.isMatch;

  /// Face similarity score from recto (primary).
  double? get faceSimilarityScore =>
      rectoResult?.faceVerification?.similarityScore ??
      versoResult?.faceVerification?.similarityScore;

  /// Selfie captured image.
  Uint8List? get selfieImage => selfieResult?.capturedImage;

  /// Recto aligned document image.
  Uint8List? get rectoImage => rectoResult?.alignedDocument;

  /// Verso aligned document image.
  Uint8List? get versoImage => versoResult?.alignedDocument;

  // Backwards compatibility aliases.
  Uint8List? get selfieImageBytes => selfieImage;
  Uint8List? get rectoImageBytes => rectoImage;
  Uint8List? get versoImageBytes => versoImage;

  /// Face verification result (from recto or verso).
  FaceResult? get faceResult =>
      rectoResult?.faceVerification ?? versoResult?.faceVerification;

  /// Recto extraction (alias).
  DocumentData? get rectoExtraction => rectoResult?.extraction;

  /// Verso extraction (alias).
  DocumentData? get versoExtraction => versoResult?.extraction;

  /// Overall authenticity score (average of available scores).
  double get authenticityScore {
    final scores = <double>[];
    if (rectoResult != null) scores.add(rectoResult!.score);
    if (versoResult != null) scores.add(versoResult!.score);
    if (scores.isEmpty) return 0.0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  /// Recto authenticity score.
  double? get rectoAuthenticityScore => rectoResult?.score;

  /// Verso authenticity score.
  double? get versoAuthenticityScore => versoResult?.score;

  /// Whether any extracted photos exist.
  bool get hasExtractedPhotos =>
      (rectoResult?.extractedPhotos.isNotEmpty ?? false) ||
      (versoResult?.extractedPhotos.isNotEmpty ?? false);

  /// All extracted photos from both recto and verso.
  List<ExtractedPhoto> get allExtractedPhotos => [
        ...?rectoResult?.extractedPhotos,
        ...?versoResult?.extractedPhotos,
      ];

  factory KYCResult.error(String message, {String? errorCode}) {
    return KYCResult(
      success: false,
      overallStatus: VerificationStatus.error,
      errorMessage: message,
      errorCode: errorCode,
    );
  }

  factory KYCResult.fromJson(Map<String, dynamic> json) {
    final selfieData = (json['selfieResult'] ?? json['selfie_result']) as Map<String, dynamic>?;
    final rectoData = (json['rectoResult'] ?? json['recto_result']) as Map<String, dynamic>?;
    final versoData = (json['versoResult'] ?? json['verso_result']) as Map<String, dynamic>?;
    final amlData = (json['amlScreening'] ?? json['aml_screening']) as Map<String, dynamic>?;

    return KYCResult(
      success: json['success'] as bool? ?? false,
      overallStatus: VerificationStatus.fromString(
          (json['overallStatus'] ?? json['overall_status']) as String?),
      sessionId: (json['sessionId'] ?? json['session_id']) as String?,
      selfieResult: selfieData != null ? SelfieResult.fromJson(selfieData) : null,
      rectoResult: rectoData != null ? DocumentResult.fromJson(rectoData) : null,
      versoResult: versoData != null ? DocumentResult.fromJson(versoData) : null,
      amlScreening: amlData != null ? AMLScreening.fromJson(amlData) : null,
      rejectionReason: (json['rejectionReason'] ?? json['rejection_reason']) as String?,
      rejectionMessage: (json['rejectionMessage'] ?? json['rejection_message']) as String?,
      fraudIndicators:
          ((json['fraudIndicators'] ?? json['fraud_indicators']) as List<dynamic>?)?.cast<String>() ?? [],
      totalProcessingTimeMs:
          ((json['totalProcessingTimeMs'] ?? json['total_processing_time_ms']) as num?)?.toInt() ?? 0,
      errorMessage: (json['errorMessage'] ?? json['error_message']) as String?,
      errorCode: (json['errorCode'] ?? json['error_code']) as String?,
    );
  }

  /// Parse from a raw JSON string (as received from the JS bridge).
  factory KYCResult.fromJsonString(String jsonString) {
    try {
      final map = jsonDecode(jsonString) as Map<String, dynamic>;
      return KYCResult.fromJson(map);
    } catch (e) {
      return KYCResult.error('Failed to parse result: $e');
    }
  }
}
