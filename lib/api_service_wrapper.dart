import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';

typedef TokenProvider = Future<String?> Function();
typedef RefreshTokenHandler = Future<String?> Function();

/// Custom API Exception
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;

  ApiException(this.message, {this.statusCode, this.data});

  @override
  String toString() => "ApiException($statusCode): $message ${data != null ? " - $data" : ""}";
}

class ApiService {
  /* -------------------------------------------------------------------------- */
  /*                                  Variables                                 */
  /* -------------------------------------------------------------------------- */
  final String baseUrl;
  final Dio _dio;
  final TokenProvider? tokenProvider;
  final RefreshTokenHandler? refreshTokenHandler;

  // Configurable options
  final bool addLogging;
  final Map<String, dynamic>? defaultHeaders;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;
  final bool enableCache;
  final CachePolicy cachePolicy;
  final Duration cacheStaleDuration;
  final int maxRetries;
  final int backoffFactor;
  final List<Interceptor>? customInterceptors;

  /* -------------------------------------------------------------------------- */
  /*                                   Methods                                  */
  /* -------------------------------------------------------------------------- */

  ApiService({
    required this.baseUrl,
    this.tokenProvider,
    this.refreshTokenHandler,
    Dio? dio,
    this.addLogging = false,
    this.defaultHeaders,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 15),
    this.sendTimeout = const Duration(seconds: 10),
    this.enableCache = true,
    this.cachePolicy = CachePolicy.request,
    this.cacheStaleDuration = const Duration(days: 7),
    this.maxRetries = 3,
    this.backoffFactor = 2,
    this.customInterceptors,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: connectTimeout,
               receiveTimeout: receiveTimeout,
               sendTimeout: sendTimeout,
               headers: defaultHeaders,
             ),
           ) {
    // Add cache if enabled
    if (enableCache) {
      _dio.interceptors.add(
        DioCacheInterceptor(
          options: CacheOptions(store: MemCacheStore(), policy: cachePolicy, priority: CachePriority.normal, maxStale: cacheStaleDuration),
        ),
      );
    }

    // Add logging
    if (addLogging) {
      _dio.interceptors.add(LogInterceptor(responseBody: true, requestBody: true));
    }

    // Add custom interceptors if provided
    if (customInterceptors != null) {
      _dio.interceptors.addAll(customInterceptors!);
    }

    // Add auth + retry logic
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Attach token
          if (tokenProvider != null) {
            final token = await tokenProvider!();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          // Handle 401 -> try refresh token
          if (e.response?.statusCode == 401 && refreshTokenHandler != null) {
            try {
              final newToken = await refreshTokenHandler!();
              if (newToken != null) {
                e.requestOptions.headers['Authorization'] = 'Bearer $newToken';

                final cloneReq = await _dio.fetch(e.requestOptions);
                return handler.resolve(cloneReq);
              }
            } catch (_) {
              return handler.next(e);
            }
          }

          // Retry with exponential backoff
          if (e.type == DioExceptionType.connectionError) {
            int retryCount = e.requestOptions.extra["retryCount"] ?? 0;
            if (retryCount < maxRetries) {
              final delay = Duration(milliseconds: 500 * pow(backoffFactor, retryCount).toInt());

              await Future.delayed(delay);

              final options = e.requestOptions;
              options.extra["retryCount"] = retryCount + 1;

              try {
                final retryResponse = await _dio.fetch(options);
                return handler.resolve(retryResponse);
              } catch (err) {
                return handler.next(e);
              }
            }
          }

          // Forward as custom exception
          return handler.reject(
            DioException(
              requestOptions: e.requestOptions,
              error: ApiException(e.message ?? "Unknown error", statusCode: e.response?.statusCode, data: e.response?.data),
              response: e.response,
              type: e.type,
            ),
          );
        },
      ),
    );
  }

  /// Public methods
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _safeCall(() => _dio.get(path, queryParameters: queryParameters));

  Future<Response> post(String path, {dynamic data}) => _safeCall(() => _dio.post(path, data: data));

  Future<Response> put(String path, {dynamic data}) => _safeCall(() => _dio.put(path, data: data));

  Future<Response> delete(String path, {dynamic data}) => _safeCall(() => _dio.delete(path, data: data));

  /// Wrap all calls into ApiException
  Future<Response> _safeCall(Future<Response> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      if (e.error is ApiException) {
        throw e.error as ApiException; // rethrow the custom exception
      }
      throw ApiException(e.message ?? "Request failed", statusCode: e.response?.statusCode, data: e.response?.data);
    }
  }

  /* -------------------------------------------------------------------------- */
  /*                                 Properties                                 */
  /* -------------------------------------------------------------------------- */

  Dio get dio => _dio;
}
