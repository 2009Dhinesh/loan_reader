/// Exception thrown for API failures with a human friendly message.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code, this.details});

  final String message;
  final int? statusCode;
  final String? code;
  final dynamic details;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidation => statusCode == 422;

  List<String> get fieldErrors {
    final value = details;
    if (value is Map) {
      final missing = value['missing'];
      if (missing is List) return missing.map((e) => e.toString()).toList();
      final errors = value['errors'];
      if (errors is List) return errors.map((e) => e.toString()).toList();
    }
    if (value is List) return value.map((e) => e.toString()).toList();
    return const [];
  }

  @override
  String toString() => message;
}
