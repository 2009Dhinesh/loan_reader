import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

class UploadFile {
  UploadFile({required this.bytes, required this.filename, this.field = 'file'});

  final Uint8List bytes;
  final String filename;
  final String field;
}

/// Thin HTTP client that injects the bearer token and unwraps the API envelope.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    this.token,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 45),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String? token;
  final http.Client _http;
  final Duration timeout;

  ApiClient copyWith({String? baseUrl, String? token}) {
    return ApiClient(
      baseUrl: baseUrl ?? this.baseUrl,
      token: token ?? this.token,
      httpClient: _http,
      timeout: timeout,
    );
  }

  Map<String, String> get _headers {
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final url = '$baseUrl$normalized';
    final uri = Uri.parse(url);
    if (query == null || query.isEmpty) return uri;
    final stringQuery = <String, String>{};
    query.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        stringQuery[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: {...uri.queryParameters, ...stringQuery});
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    return _send(() => _http.get(_uri(path, query), headers: _headers));
  }

  Future<dynamic> post(String path, {Object? body}) async {
    return _send(
      () => _http.post(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? {}),
      ),
    );
  }

  Future<dynamic> put(String path, {Object? body}) async {
    return _send(
      () => _http.put(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? {}),
      ),
    );
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    return _send(
      () => _http.patch(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body ?? {}),
      ),
    );
  }

  Future<dynamic> delete(String path, {Object? body}) async {
    return _send(
      () => _http.delete(
        _uri(path),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  /// Multipart upload supporting mixed form fields and files.
  Future<dynamic> upload(
    String path, {
    Map<String, String> fields = const {},
    List<UploadFile> files = const [],
  }) async {
    final request = http.MultipartRequest('POST', _uri(path));
    request.headers.addAll(_headers);
    request.fields.addAll(fields);
    for (final file in files) {
      request.files.add(
        http.MultipartFile.fromBytes(file.field, file.bytes, filename: file.filename),
      );
    }
    try {
      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      return _decode(response);
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(_networkMessage(error));
    }
  }

  /// Downloads an authenticated binary resource (document or assessment image).
  Future<Uint8List> fetchBytes(String path) async {
    try {
      final response = await _http.get(_uri(path), headers: _headers).timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      throw ApiException('Could not load this file.', statusCode: response.statusCode);
    } on TimeoutException {
      throw ApiException('The server took too long to respond.');
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(_networkMessage(error));
    }
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(timeout);
      return _decode(response);
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(_networkMessage(error));
    }
  }

  dynamic _decode(http.Response response) {
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
    }

    final success = decoded is Map && decoded['success'] == true;
    if (response.statusCode >= 200 && response.statusCode < 300 && success) {
      return decoded['data'];
    }

    String message = 'Something went wrong. Please try again.';
    String? code;
    dynamic details;
    if (decoded is Map) {
      final raw = decoded['message'] ?? decoded['error'];
      if (raw is String) {
        message = raw;
      } else if (decoded['error'] is Map) {
        final error = decoded['error'] as Map;
        code = error['code']?.toString();
        details = error['details'];
        message = error['message']?.toString() ?? message;
      }
      code ??= decoded['error'] is Map ? (decoded['error'] as Map)['code']?.toString() : null;
    }
    if (response.statusCode == 401) {
      message = decoded is Map && (decoded['message'] is String)
          ? decoded['message'] as String
          : 'Your session has expired. Please sign in again.';
    }
    throw ApiException(
      _cleanMessage(message),
      statusCode: response.statusCode,
      code: code,
      details: details,
    );
  }

  String _cleanMessage(String message) {
    if (message.isEmpty) return 'Something went wrong. Please try again.';
    return message;
  }

  String _networkMessage(Object error) {
    final text = error.toString();
    if (text.contains('SocketException') || text.contains('Connection refused') || text.contains('Failed host lookup')) {
      return 'Cannot reach the ClaimShield server. Check your connection and the API address in Settings.';
    }
    return 'Network error. Please try again.';
  }

  void dispose() => _http.close();
}
