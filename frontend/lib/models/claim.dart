import 'parsing.dart';

class TimelineStage {
  final String key;
  final String label;
  final String icon;
  final String state; // completed | current | pending
  final DateTime? timestamp;
  final String? note;

  const TimelineStage({
    required this.key,
    required this.label,
    this.icon = '',
    this.state = 'pending',
    this.timestamp,
    this.note,
  });

  factory TimelineStage.fromJson(Map<String, dynamic> json) {
    return TimelineStage(
      key: parseString(json['key']),
      label: parseString(json['label']),
      icon: parseString(json['icon']),
      state: parseString(json['state'], 'pending'),
      timestamp: parseDateTime(json['timestamp']),
      note: json['note']?.toString(),
    );
  }

  bool get isCompleted => state == 'completed';
  bool get isCurrent => state == 'current';
  bool get isPending => state == 'pending';
}

class OcrField {
  final String key;
  final String label;
  final String value;

  const OcrField({required this.key, required this.label, required this.value});
}

class ClaimDocument {
  final int id;
  final int claimId;
  final String docType;
  final String fileName;
  final String? mimeType;
  final int? fileSize;
  final String? fileUrl;
  final String? ocrText;
  final Map<String, dynamic> ocrFields;
  final String verificationStatus;
  final double? readabilityScore;
  final String? engine;
  final String mode;
  final String? notes;
  final DateTime? uploadedAt;

  const ClaimDocument({
    required this.id,
    required this.claimId,
    required this.docType,
    required this.fileName,
    this.mimeType,
    this.fileSize,
    this.fileUrl,
    this.ocrText,
    this.ocrFields = const {},
    this.verificationStatus = 'pending',
    this.readabilityScore,
    this.engine,
    this.mode = 'real',
    this.notes,
    this.uploadedAt,
  });

  factory ClaimDocument.fromJson(Map<String, dynamic> json) {
    return ClaimDocument(
      id: parseInt(json['id']),
      claimId: parseInt(json['claim_id']),
      docType: parseString(json['doc_type']),
      fileName: parseString(json['file_name']),
      mimeType: json['mime_type']?.toString(),
      fileSize: json['file_size'] == null ? null : parseInt(json['file_size']),
      fileUrl: json['file_url']?.toString(),
      ocrText: json['ocr_text']?.toString(),
      ocrFields: parseMap(json['ocr_fields']),
      verificationStatus: parseString(json['verification_status'], 'pending'),
      readabilityScore: parseDouble(json['readability_score']),
      engine: json['engine']?.toString(),
      mode: parseString(json['mode'], 'real'),
      notes: json['notes']?.toString(),
      uploadedAt: parseDateTime(json['uploaded_at']),
    );
  }

  static const Map<String, String> fieldLabels = {
    'registration_number': 'Registration Number',
    'policy_number': 'Policy Number',
    'licence_number': 'Licence Number',
    'name': 'Name',
    'insurer': 'Insurer',
    'vehicle_model': 'Vehicle Model',
    'chassis_number': 'Chassis Number',
    'engine_number': 'Engine Number',
    'coverage_amount': 'Coverage Amount',
    'valid_from': 'Valid From',
    'valid_to': 'Valid To',
    'date_of_birth': 'Date of Birth',
  };

  List<OcrField> get fieldList {
    final result = <OcrField>[];
    for (final entry in ocrFields.entries) {
      final value = entry.value?.toString().trim() ?? '';
      if (value.isEmpty) continue;
      result.add(
        OcrField(
          key: entry.key,
          label: fieldLabels[entry.key] ?? _humanize(entry.key),
          value: value,
        ),
      );
    }
    return result;
  }

  bool get isVerified => verificationStatus == 'verified';
  bool get needsReview => verificationStatus == 'needs_review' || verificationStatus == 'failed';
  bool get isDemo => mode == 'demo';

  static String _humanize(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }
}

class DamageAssessment {
  final int id;
  final int claimId;
  final String category;
  final double confidence;
  final String severity;
  final String? location;
  final Map<String, dynamic> scores;
  final String? engine;
  final String mode;
  final String? notes;
  final String? imageUrl;
  final DateTime? createdAt;

  const DamageAssessment({
    required this.id,
    required this.claimId,
    required this.category,
    this.confidence = 0,
    this.severity = 'moderate',
    this.location,
    this.scores = const {},
    this.engine,
    this.mode = 'real',
    this.notes,
    this.imageUrl,
    this.createdAt,
  });

  factory DamageAssessment.fromJson(Map<String, dynamic> json) {
    return DamageAssessment(
      id: parseInt(json['id']),
      claimId: parseInt(json['claim_id']),
      category: parseString(json['category']),
      confidence: parseDouble(json['confidence']) ?? 0,
      severity: parseString(json['severity'], 'moderate'),
      location: json['location']?.toString(),
      scores: parseMap(json['scores']),
      engine: json['engine']?.toString(),
      mode: parseString(json['mode'], 'real'),
      notes: json['notes']?.toString(),
      imageUrl: json['image_url']?.toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }

  bool get isDemo => mode == 'heuristic_demo';
  String get categoryLabel => _humanize(category);

  List<MapEntry<String, double>> get scoreEntries {
    final entries = <MapEntry<String, double>>[];
    for (final entry in scores.entries) {
      final value = parseDouble(entry.value);
      if (value != null) entries.add(MapEntry(entry.key, value));
    }
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  static String _humanize(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }
}

class EvidenceItem {
  final String key;
  final String label;
  final String state; // complete | pending | warning
  final String detail;
  final String category;
  final int weight;

  const EvidenceItem({
    required this.key,
    required this.label,
    this.state = 'pending',
    this.detail = '',
    this.category = '',
    this.weight = 0,
  });

  factory EvidenceItem.fromJson(Map<String, dynamic> json) {
    return EvidenceItem(
      key: parseString(json['key']),
      label: parseString(json['label']),
      state: parseString(json['state'], 'pending'),
      detail: parseString(json['detail']),
      category: parseString(json['category']),
      weight: parseInt(json['weight']),
    );
  }

  bool get isComplete => state == 'complete';
  bool get isWarning => state == 'warning';
  bool get isPending => state == 'pending';
}

class EvidenceCheck {
  final int id;
  final int claimId;
  final double completeness;
  final String status;
  final List<EvidenceItem> checklist;
  final List<String> missing;
  final List<String> actions;
  final String mode;
  final DateTime? createdAt;

  const EvidenceCheck({
    required this.id,
    required this.claimId,
    this.completeness = 0,
    this.status = 'incomplete',
    this.checklist = const [],
    this.missing = const [],
    this.actions = const [],
    this.mode = 'rule_based',
    this.createdAt,
  });

  factory EvidenceCheck.fromJson(Map<String, dynamic> json) {
    return EvidenceCheck(
      id: parseInt(json['id']),
      claimId: parseInt(json['claim_id']),
      completeness: parseDouble(json['completeness']) ?? 0,
      status: parseString(json['status'], 'incomplete'),
      checklist: (json['checklist'] as List? ?? [])
          .map((item) => EvidenceItem.fromJson(parseMap(item)))
          .toList(),
      missing: parseStringList(json['missing']),
      actions: parseStringList(json['actions']),
      mode: parseString(json['mode'], 'rule_based'),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class FraudIndicator {
  final String code;
  final String label;
  final String detail;
  final String severity;
  final int points;

  const FraudIndicator({
    required this.code,
    required this.label,
    this.detail = '',
    this.severity = 'info',
    this.points = 0,
  });

  factory FraudIndicator.fromJson(Map<String, dynamic> json) {
    return FraudIndicator(
      code: parseString(json['code']),
      label: parseString(json['label']),
      detail: parseString(json['detail']),
      severity: parseString(json['severity'], 'info'),
      points: parseInt(json['points']),
    );
  }
}

class FraudAssessment {
  final int id;
  final int claimId;
  final double riskScore;
  final String riskLevel;
  final List<FraudIndicator> indicators;
  final String? modelName;
  final String mode;
  final String recommendation;
  final Map<String, dynamic> features;
  final String? disclaimer;
  final DateTime? createdAt;

  const FraudAssessment({
    required this.id,
    required this.claimId,
    this.riskScore = 0,
    this.riskLevel = 'low',
    this.indicators = const [],
    this.modelName,
    this.mode = 'rules',
    this.recommendation = '',
    this.features = const {},
    this.disclaimer,
    this.createdAt,
  });

  factory FraudAssessment.fromJson(Map<String, dynamic> json) {
    return FraudAssessment(
      id: parseInt(json['id']),
      claimId: parseInt(json['claim_id']),
      riskScore: parseDouble(json['risk_score']) ?? 0,
      riskLevel: parseString(json['risk_level'], 'low'),
      indicators: (json['indicators'] as List? ?? [])
          .map((item) => FraudIndicator.fromJson(parseMap(item)))
          .toList(),
      modelName: json['model_name']?.toString(),
      mode: parseString(json['mode'], 'rules'),
      recommendation: parseString(json['recommendation']),
      features: parseMap(json['features']),
      disclaimer: json['disclaimer']?.toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class RepairLineItem {
  final String category;
  final String label;
  final String? part;
  final String severity;
  final double confidence;
  final double rangeLow;
  final double rangeHigh;
  final double amount;
  final String? source;

  const RepairLineItem({
    required this.category,
    required this.label,
    this.part,
    this.severity = 'moderate',
    this.confidence = 0,
    this.rangeLow = 0,
    this.rangeHigh = 0,
    this.amount = 0,
    this.source,
  });

  factory RepairLineItem.fromJson(Map<String, dynamic> json) {
    return RepairLineItem(
      category: parseString(json['category']),
      label: parseString(json['label']),
      part: json['part']?.toString(),
      severity: parseString(json['severity'], 'moderate'),
      confidence: parseDouble(json['confidence']) ?? 0,
      rangeLow: parseDouble(json['range_low']) ?? 0,
      rangeHigh: parseDouble(json['range_high']) ?? 0,
      amount: parseDouble(json['amount']) ?? 0,
      source: json['source']?.toString(),
    );
  }
}

class RepairEstimate {
  final int id;
  final int claimId;
  final String currency;
  final List<RepairLineItem> lineItems;
  final double subtotal;
  final double laborCost;
  final double taxAmount;
  final double totalAmount;
  final String? disclaimer;
  final String mode;
  final String? costTableNote;
  final DateTime? createdAt;

  const RepairEstimate({
    required this.id,
    required this.claimId,
    this.currency = 'INR',
    this.lineItems = const [],
    this.subtotal = 0,
    this.laborCost = 0,
    this.taxAmount = 0,
    this.totalAmount = 0,
    this.disclaimer,
    this.mode = 'configured_cost_table',
    this.costTableNote,
    this.createdAt,
  });

  factory RepairEstimate.fromJson(Map<String, dynamic> json) {
    return RepairEstimate(
      id: parseInt(json['id']),
      claimId: parseInt(json['claim_id']),
      currency: parseString(json['currency'], 'INR'),
      lineItems: (json['line_items'] as List? ?? [])
          .map((item) => RepairLineItem.fromJson(parseMap(item)))
          .toList(),
      subtotal: parseDouble(json['subtotal']) ?? 0,
      laborCost: parseDouble(json['labor_cost']) ?? 0,
      taxAmount: parseDouble(json['tax_amount']) ?? 0,
      totalAmount: parseDouble(json['total_amount']) ?? 0,
      disclaimer: json['disclaimer']?.toString(),
      mode: parseString(json['mode'], 'configured_cost_table'),
      costTableNote: json['cost_table_note']?.toString(),
      createdAt: parseDateTime(json['created_at']),
    );
  }
}

class PolicyCheck {
  final String key;
  final String label;
  final String state; // pass | fail | unknown
  final String detail;

  const PolicyCheck({
    required this.key,
    required this.label,
    this.state = 'unknown',
    this.detail = '',
  });

  factory PolicyCheck.fromJson(Map<String, dynamic> json) {
    return PolicyCheck(
      key: parseString(json['key']),
      label: parseString(json['label']),
      state: parseString(json['state'], 'unknown'),
      detail: parseString(json['detail']),
    );
  }

  bool get passed => state == 'pass';
  bool get failed => state == 'fail';
}

class PolicyValidation {
  final String status;
  final bool valid;
  final List<PolicyCheck> checks;
  final List<String> missingFields;
  final String summary;
  final double? coverageAmount;
  final double? deductible;
  final String? policyType;
  final String? insurerName;
  final String? policyNumber;
  final String? policyStart;
  final String? policyEnd;
  final String mode;

  const PolicyValidation({
    required this.status,
    this.valid = false,
    this.checks = const [],
    this.missingFields = const [],
    this.summary = '',
    this.coverageAmount,
    this.deductible,
    this.policyType,
    this.insurerName,
    this.policyNumber,
    this.policyStart,
    this.policyEnd,
    this.mode = 'rule_based',
  });

  factory PolicyValidation.fromJson(Map<String, dynamic> json) {
    return PolicyValidation(
      status: parseString(json['status'], 'unverified'),
      valid: json['valid'] as bool? ?? false,
      checks: (json['checks'] as List? ?? [])
          .map((item) => PolicyCheck.fromJson(parseMap(item)))
          .toList(),
      missingFields: parseStringList(json['missing_fields']),
      summary: parseString(json['summary']),
      coverageAmount: parseDouble(json['coverage_amount']),
      deductible: parseDouble(json['deductible']),
      policyType: json['policy_type']?.toString(),
      insurerName: json['insurer_name']?.toString(),
      policyNumber: json['policy_number']?.toString(),
      policyStart: json['policy_start']?.toString(),
      policyEnd: json['policy_end']?.toString(),
      mode: parseString(json['mode'], 'rule_based'),
    );
  }

  static const PolicyValidation empty = PolicyValidation(status: 'unverified');
}

class Claim {
  final int id;
  final String claimReference;
  final int? vehicleId;
  final int? policyId;
  final String policyNumber;
  final String vehicleRegistration;
  final String? vehicleModel;
  final String vehicleType;
  final DateTime? accidentDate;
  final String? accidentTime;
  final String accidentLocation;
  final String accidentDescription;
  final String accidentType;
  final String? contactPhone;
  final String? contactEmail;
  final String status;
  final String statusLabel;
  final int progressPercent;
  final double? estimatedRepairCost;
  final String? riskLevel;
  final double? riskScore;
  final PolicyValidation? policyValidation;
  final String? decisionNotes;
  final DateTime? decidedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int documentCount;
  final List<String> documentTypes;
  final List<String> damageCategories;
  final DamageAssessment? latestDamage;
  final double? evidenceCompleteness;
  final List<ClaimDocument> documents;
  final List<DamageAssessment> damageAssessments;
  final List<EvidenceCheck> evidenceChecks;
  final List<FraudAssessment> fraudAssessments;
  final List<RepairEstimate> repairEstimates;
  final List<TimelineStage> timeline;

  const Claim({
    required this.id,
    required this.claimReference,
    this.vehicleId,
    this.policyId,
    required this.policyNumber,
    required this.vehicleRegistration,
    this.vehicleModel,
    this.vehicleType = 'car',
    this.accidentDate,
    this.accidentTime,
    this.accidentLocation = '',
    this.accidentDescription = '',
    this.accidentType = 'collision',
    this.contactPhone,
    this.contactEmail,
    this.status = 'submitted',
    this.statusLabel = 'Claim Submitted',
    this.progressPercent = 0,
    this.estimatedRepairCost,
    this.riskLevel,
    this.riskScore,
    this.policyValidation,
    this.decisionNotes,
    this.decidedAt,
    this.createdAt,
    this.updatedAt,
    this.documentCount = 0,
    this.documentTypes = const [],
    this.damageCategories = const [],
    this.latestDamage,
    this.evidenceCompleteness,
    this.documents = const [],
    this.damageAssessments = const [],
    this.evidenceChecks = const [],
    this.fraudAssessments = const [],
    this.repairEstimates = const [],
    this.timeline = const [],
  });

  factory Claim.fromJson(Map<String, dynamic> json) {
    return Claim(
      id: parseInt(json['id']),
      claimReference: parseString(json['claim_reference']),
      vehicleId: json['vehicle_id'] == null ? null : parseInt(json['vehicle_id']),
      policyId: json['policy_id'] == null ? null : parseInt(json['policy_id']),
      policyNumber: parseString(json['policy_number']),
      vehicleRegistration: parseString(json['vehicle_registration']),
      vehicleModel: json['vehicle_model']?.toString(),
      vehicleType: parseString(json['vehicle_type'], 'car'),
      accidentDate: parseDateOnly(json['accident_date']),
      accidentTime: json['accident_time']?.toString(),
      accidentLocation: parseString(json['accident_location']),
      accidentDescription: parseString(json['accident_description']),
      accidentType: parseString(json['accident_type'], 'collision'),
      contactPhone: json['contact_phone']?.toString(),
      contactEmail: json['contact_email']?.toString(),
      status: parseString(json['status'], 'submitted'),
      statusLabel: parseString(json['status_label'], 'Claim Submitted'),
      progressPercent: parseInt(json['progress_percent']),
      estimatedRepairCost: parseDouble(json['estimated_repair_cost']),
      riskLevel: json['risk_level']?.toString(),
      riskScore: parseDouble(json['risk_score']),
      policyValidation: json['policy_validation'] == null
          ? null
          : PolicyValidation.fromJson(parseMap(json['policy_validation'])),
      decisionNotes: json['decision_notes']?.toString(),
      decidedAt: parseDateTime(json['decided_at']),
      createdAt: parseDateTime(json['created_at']),
      updatedAt: parseDateTime(json['updated_at']),
      documentCount: parseInt(json['document_count']),
      documentTypes: parseStringList(json['document_types']),
      damageCategories: parseStringList(json['damage_categories']),
      latestDamage: json['latest_damage'] == null
          ? null
          : DamageAssessment.fromJson(parseMap(json['latest_damage'])),
      evidenceCompleteness: parseDouble(json['evidence_completeness']),
      documents: (json['documents'] as List? ?? [])
          .map((item) => ClaimDocument.fromJson(parseMap(item)))
          .toList(),
      damageAssessments: (json['damage_assessments'] as List? ?? [])
          .map((item) => DamageAssessment.fromJson(parseMap(item)))
          .toList(),
      evidenceChecks: (json['evidence_checks'] as List? ?? [])
          .map((item) => EvidenceCheck.fromJson(parseMap(item)))
          .toList(),
      fraudAssessments: (json['fraud_assessments'] as List? ?? [])
          .map((item) => FraudAssessment.fromJson(parseMap(item)))
          .toList(),
      repairEstimates: (json['repair_estimates'] as List? ?? [])
          .map((item) => RepairEstimate.fromJson(parseMap(item)))
          .toList(),
      timeline: (json['timeline'] as List? ?? [])
          .map((item) => TimelineStage.fromJson(parseMap(item)))
          .toList(),
    );
  }

  EvidenceCheck? get latestEvidence => evidenceChecks.isEmpty ? null : evidenceChecks.first;
  FraudAssessment? get latestFraud => fraudAssessments.isEmpty ? null : fraudAssessments.first;
  RepairEstimate? get latestRepair => repairEstimates.isEmpty ? null : repairEstimates.first;

  bool get isDecided => status == 'approved' || status == 'rejected';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  String get vehicleTitle {
    final model = vehicleModel?.trim() ?? '';
    return model.isEmpty ? vehicleRegistration : model;
  }
}
