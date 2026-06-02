import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  // ← URL do servidor — ajusta aqui
  static const _baseUrl = 'https://ngola.proudminds.co.ao/ngolarest/api';

  late final Dio _dio;
  final _storage = const FlutterSecureStorage();

  ApiClient() {
    _dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      // Não seguir redirects automáticos — queremos ver o erro
      followRedirects: false,
      validateStatus: (status) => status != null && status < 500,
    ));

    _dio.interceptors.add(_AuthInterceptor(_storage));
    // _dio.interceptors.add(LogInterceptor(
    //   requestBody: true,
    //   responseBody: true,
    //   logPrint: (o) => print('[API] $o'),
    // ));
  }

  Future<Response> get(String path, {Map<String, dynamic>? params}) =>
      _safeCall(() => _dio.get(path, queryParameters: params));

  Future<Response> post(String path, {dynamic data}) =>
      _safeCall(() => _dio.post(path, data: data));

  Future<Response> patch(String path, {dynamic data}) =>
      _safeCall(() => _dio.patch(path, data: data));

  Future<Response> delete(String path) =>
      _safeCall(() => _dio.delete(path));

  Future<Response> _safeCall(Future<Response> Function() fn) async {
    try {
      final res = await fn();

      // Redireccionou para HTML (login page)
      if (res.statusCode == 301 || res.statusCode == 302 ||
          res.statusCode == 303 || res.statusCode == 307) {
        throw const ApiException(
            message: 'Sessão expirada. Faz login novamente.',
            statusCode: 401);
      }

      // Resposta HTML em vez de JSON
      if (res.data is String && (res.data as String).contains('<!DOCTYPE')) {
        throw const ApiException(
            message: 'Servidor devolveu HTML em vez de JSON. Verifica o URL da API.',
            statusCode: 500);
      }

      // 401 — não autenticado
      if (res.statusCode == 401) {
        throw ApiException(
            message: res.data?['message'] ?? 'Não autenticado.',
            statusCode: 401);
      }

      // 422 — validação
      if (res.statusCode == 422) {
        throw ApiException(
            message: res.data?['message'] ?? 'Dados inválidos.',
            statusCode: 422,
            errors: res.data?['errors']);
      }

      return res;
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw const ApiException(message: 'Tempo esgotado. Verifica a rede.');
      }
      if (e.type == DioExceptionType.connectionError) {
        throw const ApiException(message: 'Sem ligação ao servidor.');
      }
      throw ApiException(message: e.message ?? 'Erro de rede desconhecido.');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: e.toString());
    }
  }
}

// ── Interceptor: injeta Bearer token ─────────────────────────────────
class _AuthInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;
  _AuthInterceptor(this._storage);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _storage.read(key: 'auth_token');
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic errors;

  const ApiException({
    required this.message,
    this.statusCode,
    this.errors,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isValidation   => statusCode == 422;

  @override
  String toString() => message;
}