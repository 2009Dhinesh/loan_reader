import 'package:intl/intl.dart';

class AppFormat {
  AppFormat._();

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String currency(num? value) {
    if (value == null) return '—';
    return _inr.format(value);
  }

  static String compactCurrency(num? value) {
    if (value == null) return '—';
    if (value >= 10000000) return '₹${(value / 10000000).toStringAsFixed(2)} Cr';
    if (value >= 100000) return '₹${(value / 100000).toStringAsFixed(2)} L';
    if (value >= 1000) return '₹${(value / 1000).toStringAsFixed(1)}k';
    return '₹${value.toStringAsFixed(0)}';
  }

  static String date(DateTime? value, {String fallback = '—'}) {
    if (value == null) return fallback;
    return DateFormat('dd MMM yyyy').format(value.toLocal());
  }

  static String dateTime(DateTime? value, {String fallback = '—'}) {
    if (value == null) return fallback;
    return DateFormat('dd MMM yyyy, hh:mm a').format(value.toLocal());
  }

  static String time(DateTime? value, {String fallback = '—'}) {
    if (value == null) return fallback;
    return DateFormat('hh:mm a').format(value.toLocal());
  }

  static String monthLabel(String yyyyMm) {
    try {
      final parts = yyyyMm.split('-');
      return DateFormat('MMM').format(DateTime(int.parse(parts[0]), int.parse(parts[1])));
    } catch (_) {
      return yyyyMm;
    }
  }

  static String timeAgo(DateTime? value) {
    if (value == null) return '';
    final diff = DateTime.now().difference(value.toLocal());
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return date(value);
  }

  static String percent(num? value, {int digits = 0}) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(digits)}%';
  }

  static String confidence(num? value) {
    if (value == null) return '—';
    return '${(value * 100).toStringAsFixed(0)}%';
  }

  static String labelize(String? value) {
    if (value == null || value.isEmpty) return '—';
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }
}
