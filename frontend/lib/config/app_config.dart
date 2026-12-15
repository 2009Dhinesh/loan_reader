import 'package:material_ui/material_ui.dart';

/// Static app configuration and API endpoint defaults.
class AppConfig {
  AppConfig._();

  static const String appName = 'ClaimShield AI';
  static const String tagline = 'Smarter Claims. Faster Settlements.';
  static const String version = '1.0.0';

  /// Default API base URL (deployed on Render). For local development use
  /// [localApiBase] (physical device with `adb reverse tcp:5000 tcp:5000`)
  /// or [emulatorApiBase], and set it from the Settings screen.
  static const String defaultApiBase = 'https://claimshield-api-u5gc.onrender.com/api';
  static const String localApiBase = 'http://127.0.0.1:5000/api';
  static const String emulatorApiBase = 'http://10.0.2.2:5000/api';

  static const Duration apiTimeout = Duration(seconds: 45);

  static const Map<String, String> documentTypeLabels = {
    'rc': 'Registration Certificate',
    'driving_licence': 'Driving Licence',
    'insurance_policy': 'Insurance Policy',
    'damage_photo': 'Damage Photograph',
    'supporting_evidence': 'Supporting Evidence',
    'fir': 'FIR / Police Report',
    'repair_invoice': 'Repair Invoice',
  };

  static const List<String> requiredDocumentTypes = [
    'rc',
    'driving_licence',
    'insurance_policy',
    'damage_photo',
  ];

  static const List<String> accidentTypes = [
    'collision',
    'scrape',
    'flood',
    'fire',
    'theft',
    'vandalism',
    'hail',
    'other',
  ];

  static const List<String> vehicleTypes = ['car', 'suv', 'bike', 'truck', 'van'];

  static Color documentColor(String type) {
    switch (type) {
      case 'rc':
        return const Color(0xFF2F7BFF);
      case 'driving_licence':
        return const Color(0xFF22D3EE);
      case 'insurance_policy':
        return const Color(0xFFA855F7);
      case 'damage_photo':
        return const Color(0xFFF472B6);
      case 'fir':
        return const Color(0xFFFB7185);
      case 'repair_invoice':
        return const Color(0xFF34D399);
      default:
        return const Color(0xFF60A5FA);
    }
  }
}
