import 'package:flutter_test/flutter_test.dart';

import 'package:claimshield_ai/config/app_config.dart';
import 'package:claimshield_ai/utils/formatters.dart';

void main() {
  group('AppConfig', () {
    test('declares the four mandatory claim documents', () {
      expect(AppConfig.requiredDocumentTypes, hasLength(4));
      expect(AppConfig.requiredDocumentTypes, contains('rc'));
      expect(AppConfig.requiredDocumentTypes, contains('damage_photo'));
    });

    test('every document type has a human label', () {
      for (final type in AppConfig.documentTypeLabels.keys) {
        expect(AppConfig.documentTypeLabels[type], isNotEmpty);
      }
    });
  });

  group('AppFormat', () {
    test('formats Indian rupee currency', () {
      expect(AppFormat.currency(500000), contains('5,00,000'));
    });

    test('labelizes snake_case values', () {
      expect(AppFormat.labelize('under_review'), 'Under Review');
    });
  });
}
