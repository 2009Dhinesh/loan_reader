import 'parsing.dart';

class AssistantReply {
  final String reply;
  final String intent;
  final List<String> suggestions;
  final String mode;
  final String disclaimer;

  const AssistantReply({
    required this.reply,
    this.intent = 'general',
    this.suggestions = const [],
    this.mode = 'rule_based',
    this.disclaimer = '',
  });

  factory AssistantReply.fromJson(Map<String, dynamic> json) {
    return AssistantReply(
      reply: parseString(json['reply']),
      intent: parseString(json['intent'], 'general'),
      suggestions: parseStringList(json['suggestions']),
      mode: parseString(json['mode'], 'rule_based'),
      disclaimer: parseString(json['disclaimer']),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String> suggestions;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.suggestions = const [],
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class AiModuleStatus {
  final String engine;
  final bool available;
  final String detail;
  final String? mode;

  const AiModuleStatus({
    required this.engine,
    this.available = false,
    this.detail = '',
    this.mode,
  });

  factory AiModuleStatus.fromJson(Map<String, dynamic> json) {
    return AiModuleStatus(
      engine: parseString(json['engine']),
      available: (json['available'] ?? json['tensorflow_available'] ?? json['sklearn_available']) as bool? ?? false,
      detail: parseString(json['detail']),
      mode: json['mode']?.toString(),
    );
  }
}

class AiStatus {
  final AiModuleStatus ocr;
  final AiModuleStatus imageProcessing;
  final AiModuleStatus damage;
  final AiModuleStatus fraud;
  final AiModuleStatus assistant;
  final String demoMode;

  const AiStatus({
    required this.ocr,
    required this.imageProcessing,
    required this.damage,
    required this.fraud,
    required this.assistant,
    this.demoMode = 'auto',
  });

  factory AiStatus.fromJson(Map<String, dynamic> json) {
    return AiStatus(
      ocr: AiModuleStatus.fromJson(parseMap(json['ocr'])),
      imageProcessing: AiModuleStatus.fromJson(parseMap(json['image_processing'])),
      damage: AiModuleStatus.fromJson(parseMap(json['damage_detection'])),
      fraud: AiModuleStatus.fromJson(parseMap(json['fraud_detection'])),
      assistant: AiModuleStatus.fromJson(parseMap(json['assistant'])),
      demoMode: parseString(json['demo_mode'], 'auto'),
    );
  }
}

class BackendConfig {
  final String appName;
  final String version;
  final String currency;
  final List<StatusOption> claimStatuses;
  final Map<String, String> documentTypes;
  final List<String> accidentTypes;
  final int maxUploadMb;
  final Map<String, String> disclaimers;

  const BackendConfig({
    this.appName = 'ClaimShield AI',
    this.version = '1.0.0',
    this.currency = 'INR',
    this.claimStatuses = const [],
    this.documentTypes = const {},
    this.accidentTypes = const [],
    this.maxUploadMb = 20,
    this.disclaimers = const {},
  });

  factory BackendConfig.fromJson(Map<String, dynamic> json) {
    return BackendConfig(
      appName: parseString(json['app_name'], 'ClaimShield AI'),
      version: parseString(json['version'], '1.0.0'),
      currency: parseString(json['currency'], 'INR'),
      claimStatuses: (json['claim_statuses'] as List? ?? [])
          .map((item) => StatusOption.fromJson(parseMap(item)))
          .toList(),
      documentTypes: (json['document_types'] as Map? ?? {}).map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      ),
      accidentTypes: parseStringList(json['accident_types']),
      maxUploadMb: parseInt(json['max_upload_mb'], 20),
      disclaimers: (json['disclaimers'] as Map? ?? {}).map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      ),
    );
  }

  static const BackendConfig fallback = BackendConfig();
}

class StatusOption {
  final String value;
  final String label;

  const StatusOption({required this.value, required this.label});

  factory StatusOption.fromJson(Map<String, dynamic> json) {
    return StatusOption(
      value: parseString(json['value']),
      label: parseString(json['label']),
    );
  }
}
