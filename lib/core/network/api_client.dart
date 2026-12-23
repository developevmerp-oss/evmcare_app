import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../constants/api_endpoints.dart';
import '../storage/app_preferences.dart';

class ApiException implements Exception {
  final String rawBody;
  final String message;
  final int? statusCode;

  ApiException({
    required this.rawBody,
    required this.message,
    this.statusCode,
  });

  Map<String, dynamic>? get jsonBody {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  @override
  String toString() => message;
}

/// Exact replica of Android `ApiService.java` networking & headers.
class ApiClient {
  ApiClient._() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
      ),
    );
    if (!kReleaseMode) {
      _dio.interceptors.add(_createLoggingInterceptor());
    }
  }

  Interceptor _createLoggingInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        options.extra['_reqStartMs'] = DateTime.now().millisecondsSinceEpoch;
        final buf = StringBuffer()
          ..writeln('==================== API REQUEST ====================')
          ..writeln('${options.method} ${options.uri}')
          ..writeln('Headers: ${_formatJson(options.headers)}');
        if (options.queryParameters.isNotEmpty) {
          buf.writeln('QueryParams: ${_formatJson(options.queryParameters)}');
        }
        if (options.data != null) {
          buf.writeln('Body: ${_formatBody(options.data)}');
        }
        buf.writeln('=====================================================');
        debugPrint(buf.toString());
        handler.next(options);
      },
      onResponse: (response, handler) {
        final startMs = response.requestOptions.extra['_reqStartMs'] as int?;
        final elapsed = startMs != null
            ? '${DateTime.now().millisecondsSinceEpoch - startMs}ms'
            : '-';
        final buf = StringBuffer()
          ..writeln('==================== API RESPONSE ===================')
          ..writeln(
              '${response.requestOptions.method} ${response.requestOptions.uri} -> ${response.statusCode} ($elapsed)')
          ..writeln('Response: ${_formatBody(response.data)}')
          ..writeln('=====================================================');
        debugPrint(buf.toString());
        handler.next(response);
      },
      onError: (e, handler) {
        final startMs = e.requestOptions.extra['_reqStartMs'] as int?;
        final elapsed = startMs != null
            ? '${DateTime.now().millisecondsSinceEpoch - startMs}ms'
            : '-';
        final buf = StringBuffer()
          ..writeln('===================== API ERROR =====================')
          ..writeln(
              '${e.requestOptions.method} ${e.requestOptions.uri} -> ${e.response?.statusCode ?? e.type.name} ($elapsed)')
          ..writeln('Error: ${e.message}');
        if (e.response?.data != null) {
          buf.writeln('ErrorBody: ${_formatBody(e.response?.data)}');
        }
        buf.writeln('=====================================================');
        debugPrint(buf.toString());
        handler.next(e);
      },
    );
  }

  String _formatBody(dynamic data) {
    if (data == null) return 'null';
    if (data is FormData) {
      final fields = {for (final e in data.fields) e.key: e.value};
      final files = data.files
          .map((f) => '${f.key}: ${f.value.filename} (${f.value.length} bytes)')
          .toList();
      return _formatJson({'fields': fields, 'files': files});
    }
    if (data is List<int>) {
      return '<binary ${data.length} bytes>';
    }
    return _formatJson(data);
  }

  String _formatJson(dynamic data) {
    const encoder = JsonEncoder.withIndent('  ');
    try {
      if (data is String) {
        final trimmed = data.trim();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          return encoder.convert(jsonDecode(trimmed));
        }
        return data;
      }
      return encoder.convert(data);
    } catch (_) {
      return data.toString();
    }
  }

  static final ApiClient instance = ApiClient._();
  late final Dio _dio;

  static final String _basicAuth =
      'Basic ${base64Encode(utf8.encode('admin:admin123'))}';

  Map<String, String> _buildHeaders({
    required String xApiKey,
    String contentType = 'application/json',
    String requestType = 'Patient',
    bool includeAccept = true,
  }) {
    final headers = <String, String>{
      'Content-Type': contentType,
      'Authorization': _basicAuth,
      'X-API-KEY': xApiKey,
      'RequestType': requestType,
    };
    if (includeAccept) {
      headers['Accept'] = 'application/json';
    }
    return headers;
  }

  String _currentToken() => AppPreferences.instance.token;

  /// Mirrors `ApiService.GET_REQUEST`: `X-API-KEY: "Bearer " + tokenArg`
  /// Note: when callers pass raw token, header is `"Bearer $token"`.
  /// When Android callers passed `"Bearer " + token` to GET, note backend accepts `"Bearer <token>"`.
  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    String? paramString,
    String? tokenOverride,
    bool parseJson = true,
  }) async {
    final token = tokenOverride ?? _currentToken();
    final xApiKey = token.startsWith('Bearer ') ? token : 'Bearer $token';
    var url = endpoint;
    if (paramString != null && paramString.isNotEmpty) {
      url = '$endpoint?$paramString';
    }
    try {
      final response = await _dio.get<String>(
        url,
        queryParameters: queryParams,
        options: Options(
          headers: _buildHeaders(xApiKey: xApiKey),
          responseType: ResponseType.plain,
        ),
      );
      final body = response.data ?? '';
      if (!parseJson) return body;
      try {
        return jsonDecode(body);
      } catch (_) {
        return body;
      }
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Mirrors `ApiService.POST_REQUEST`: `X-API-KEY` passed as `"Bearer " + token` (or empty on auth endpoints).
  Future<dynamic> post(
    String endpoint, {
    dynamic body,
    bool withAuth = true,
    String? tokenOverride,
    bool parseJson = true,
  }) async {
    final token = tokenOverride ?? _currentToken();
    final xApiKey = withAuth
        ? (token.startsWith('Bearer ') ? token : 'Bearer $token')
        : '';
    try {
      final response = await _dio.post<String>(
        endpoint,
        data: body ?? <String, dynamic>{},
        options: Options(
          headers: _buildHeaders(xApiKey: xApiKey),
          responseType: ResponseType.plain,
        ),
      );
      final raw = response.data ?? '';
      if (!parseJson) return raw;
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> put(
    String endpoint, {
    dynamic body,
    bool withAuth = true,
  }) async {
    final token = _currentToken();
    final xApiKey = withAuth ? 'Bearer $token' : '';
    try {
      final response = await _dio.put<String>(
        endpoint,
        data: body ?? <String, dynamic>{},
        options: Options(
          headers: _buildHeaders(xApiKey: xApiKey),
          responseType: ResponseType.plain,
        ),
      );
      final raw = response.data ?? '';
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> delete(
    String endpoint, {
    dynamic body,
    bool withAuth = true,
  }) async {
    final token = _currentToken();
    final xApiKey = withAuth ? 'Bearer $token' : '';
    try {
      final response = await _dio.delete<String>(
        endpoint,
        data: body ?? <String, dynamic>{},
        options: Options(
          headers: _buildHeaders(xApiKey: xApiKey),
          responseType: ResponseType.plain,
        ),
      );
      final raw = response.data ?? '';
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Mirrors `ApiService.UPLOAD_REQUEST` (`multipart/form-data`, `file`, `docType`, `userId="4"`).
  Future<dynamic> uploadFile(
    String endpoint, {
    required File file,
    required String docType,
    String userId = '4',
  }) async {
    final token = _currentToken();
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        filename: file.uri.pathSegments.last,
      ),
      'docType': docType,
      'userId': userId,
    });
    try {
      final response = await _dio.post<String>(
        endpoint,
        data: formData,
        options: Options(
          headers: _buildHeaders(
            xApiKey: 'Bearer $token',
            contentType: 'multipart/form-data',
            includeAccept: false,
          ),
          responseType: ResponseType.plain,
        ),
      );
      final raw = response.data ?? '';
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// Fetches image bytes with Basic + Bearer headers (mirrors Android `GET_BITMAP` / `AndroidNetworking.get`).
  Future<Uint8List?> getImageBytes(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    String requestType = 'Patient',
  }) async {
    final token = _currentToken();
    try {
      final response = await _dio.get<List<int>>(
        endpoint,
        queryParameters: queryParams,
        options: Options(
          headers: _buildHeaders(
            xApiKey: 'Bearer $token',
            requestType: requestType,
          ),
          responseType: ResponseType.bytes,
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      return Uint8List.fromList(data);
    } catch (_) {
      return null;
    }
  }

  /// Downloads file and detects `.pdf`, `.jpg`, `.png` via magic bytes (exact Android behavior).
  Future<File> downloadAndDetectFile(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String baseFileName,
    void Function(int received, int total)? onProgress,
  }) async {
    final token = _currentToken();
    final dir = await getApplicationDocumentsDirectory();
    final tempPath = '${dir.path}/$baseFileName';
    await _dio.download(
      endpoint,
      tempPath,
      queryParameters: queryParams,
      onReceiveProgress: onProgress,
      options: Options(
        headers: _buildHeaders(
          xApiKey: 'Bearer $token',
          includeAccept: false,
        ),
      ),
    );
    final tempFile = File(tempPath);
    final bytes = await tempFile.readAsBytes();
    final ext = _detectFileExtension(bytes);
    if (!baseFileName.toLowerCase().endsWith(ext)) {
      final cleanName = baseFileName.replaceAll(
        RegExp(r'\.(pdf|jpg|jpeg|png)$', caseSensitive: false),
        '',
      );
      final finalPath = '${dir.path}/$cleanName$ext';
      final renamed = await tempFile.rename(finalPath);
      return renamed;
    }
    return tempFile;
  }

  String _detectFileExtension(Uint8List bytes) {
    if (bytes.length >= 4) {
      // %PDF
      if (bytes[0] == 0x25 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x44 &&
          bytes[3] == 0x46) {
        return '.pdf';
      }
      // PNG: 89 50 4E 47
      if (bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return '.png';
      }
      // JPEG: FF D8 FF
      if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return '.jpg';
      }
    }
    final head = utf8.decode(
      bytes.take(50).toList(),
      allowMalformed: true,
    );
    if (head.contains('%PDF')) return '.pdf';
    if (head.contains('JFIF') || head.contains('Exif')) return '.jpg';
    return '.pdf';
  }

  ApiException _toApiException(DioException e) {
    final raw = e.response?.data?.toString() ?? '';
    final statusCode = e.response?.statusCode;
    String msg = statusCode != null
        ? 'Request failed ($statusCode). Please try again.'
        : 'Network request failed. Please check your connection.';
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final candidate = decoded['msg']?.toString() ??
            decoded['message']?.toString() ??
            decoded['obj']?.toString() ??
            decoded['error']?.toString();
        if (candidate != null &&
            candidate.trim().isNotEmpty &&
            candidate.trim().toLowerCase() != 'null') {
          msg = statusCode == 404
              ? 'Service not found (404). Please contact support.'
              : candidate.trim();
        }
      }
    } catch (_) {
      if (raw.isNotEmpty && raw.length < 200) msg = raw;
    }
    if (kDebugMode) {
      debugPrint('API ERROR [$statusCode] ${e.requestOptions.uri}: $raw');
    }
    return ApiException(
      rawBody: raw,
      message: msg,
      statusCode: statusCode,
    );
  }
}
