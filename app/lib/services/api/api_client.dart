import 'package:dio/dio.dart';

/// Abstraction for future FastAPI + AWS Cognito + S3 backend communication.
///
/// Currently configured for offline/mock mode; swap [baseUrl] and attach an
/// auth interceptor when the FastAPI service is deployed.
class ApiClient {
  ApiClient({
    String baseUrl = 'https://api.birdsight.ai/v1',
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 20),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  final Dio _dio;

  Dio get client => _dio;

  /// Placeholder for attaching AWS Cognito JWT tokens when auth is wired.
  void setAuthToken(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }
}
