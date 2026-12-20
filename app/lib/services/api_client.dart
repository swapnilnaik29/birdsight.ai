import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/app_models.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class BirdSightApiClient {
  BirdSightApiClient({
    required this.baseUrl,
    this.token,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  final String baseUrl;
  final String? token;
  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$cleanBase$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final h = <String, String>{};
    if (jsonBody) h['Content-Type'] = 'application/json';
    if (token != null && token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  Future<Map<String, dynamic>> _handleResponse(http.Response res) async {
    Map<String, dynamic> body = {};
    if (res.body.isNotEmpty) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    final detail = body['detail']?.toString() ??
        'Request failed (${res.statusCode}). Please check your connection.';
    throw ApiException(detail, statusCode: res.statusCode);
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(const Duration(seconds: 90));
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'Server timed out at $baseUrl. Check that the backend is running on your LAN.',
      );
    } on SocketException {
      throw ApiException(
        'Cannot reach $baseUrl. Verify both devices share the same Wi-Fi and the LAN IP is right.',
      );
    } on FormatException {
      throw ApiException('Invalid response from server.');
    } catch (e) {
      throw ApiException(e.toString());
    }
  }

  Future<Map<String, dynamic>> healthCheck() => _guard(() async {
        final res = await _client.get(_uri('/health'), headers: _headers());
        return _handleResponse(res);
      });

  Future<(String, UserProfile)> signup({
    required String displayName,
    required String email,
    required String password,
  }) =>
      _guard(() async {
        final res = await _client.post(
          _uri('/api/v1/auth/signup'),
          headers: _headers(),
          body: jsonEncode({
            'display_name': displayName,
            'email': email,
            'password': password,
          }),
        );
        final body = await _handleResponse(res);
        return (
          body['access_token'] as String,
          UserProfile.fromJson(body['user'] as Map<String, dynamic>),
        );
      });

  Future<(String, UserProfile)> login({
    required String email,
    required String password,
  }) =>
      _guard(() async {
        final res = await _client.post(
          _uri('/api/v1/auth/login'),
          headers: _headers(),
          body: jsonEncode({'email': email, 'password': password}),
        );
        final body = await _handleResponse(res);
        return (
          body['access_token'] as String,
          UserProfile.fromJson(body['user'] as Map<String, dynamic>),
        );
      });

  Future<UserProfile> getMe() => _guard(() async {
        final res =
            await _client.get(_uri('/api/v1/auth/me'), headers: _headers());
        final body = await _handleResponse(res);
        return UserProfile.fromJson(body);
      });

  Future<void> logout() => _guard(() async {
        final res =
            await _client.post(_uri('/api/v1/auth/logout'), headers: _headers());
        await _handleResponse(res);
      });

  Future<(int, int, List<SpeciesEntry>)> fetchSpecies({
    String? query,
    bool sensitiveOnly = false,
    bool audioSupportedOnly = false,
  }) =>
      _guard(() async {
        final params = <String, String>{};
        if (query != null && query.trim().isNotEmpty) {
          params['q'] = query.trim();
        }
        if (sensitiveOnly) params['sensitive_only'] = 'true';
        if (audioSupportedOnly) params['audio_supported_only'] = 'true';
        final res = await _client.get(
          _uri('/api/v1/species', params.isEmpty ? null : params),
          headers: _headers(),
        );
        final body = await _handleResponse(res);
        final list = ((body['species'] ?? []) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(SpeciesEntry.fromJson)
            .toList();
        return (
          (body['total'] as num).toInt(),
          (body['discovered_count'] as num).toInt(),
          list,
        );
      });

  Future<List<Map<String, dynamic>>> addDiscovery({
    required String speciesCode,
    String source = 'manual',
    double? confidence,
    String? notes,
  }) =>
      _guard(() async {
        final res = await _client.post(
          _uri('/api/v1/birddex/discoveries'),
          headers: _headers(),
          body: jsonEncode({
            'species_code': speciesCode,
            'source': source,
            if (confidence != null) 'confidence': confidence,
            if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          }),
        );
        final body = await _handleResponse(res);
        final rawBadges = (body['newly_awarded_badges'] ?? []) as List<dynamic>;
        return rawBadges.whereType<Map<String, dynamic>>().toList();
      });

  Future<void> removeDiscovery(String speciesCode) => _guard(() async {
        final res = await _client.delete(
          _uri('/api/v1/birddex/discoveries/$speciesCode'),
          headers: _headers(),
        );
        await _handleResponse(res);
      });

  Future<IdentificationResponse> _pollInferenceJob(
    String jobId, {
    required String source,
  }) async {
    const maxAttempts = 60;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      final res = await _client.get(
        _uri('/api/v1/identify/jobs/$jobId'),
        headers: _headers(),
      );
      final body = await _handleResponse(res);
      final status = body['status']?.toString() ?? 'pending';
      if (status == 'completed') {
        final rawResult = body['result'];
        if (rawResult is Map<String, dynamic>) {
          return IdentificationResponse.fromJson(rawResult);
        }
        throw ApiException('Identification finished without a result payload.');
      }
      if (status == 'failed') {
        throw ApiException(
          body['error']?.toString() ??
              'Could not complete $source identification. Please try again.',
        );
      }
    }
    throw ApiException(
      'Identification is taking longer than expected. Please try again.',
    );
  }

  Future<IdentificationResponse> identifyImage(String filePath) =>
      _guard(() async {
        final req = http.MultipartRequest(
            'POST', _uri('/api/v1/identify/image/async'));
        if (token != null && token!.isNotEmpty) {
          req.headers['Authorization'] = 'Bearer $token';
        }
        req.files.add(await http.MultipartFile.fromPath('file', filePath));
        final streamed = await _client.send(req);
        final res = await http.Response.fromStream(streamed);
        final body = await _handleResponse(res);
        final jobId = body['job_id']?.toString();
        if (jobId == null || jobId.isEmpty) {
          return IdentificationResponse.fromJson(body);
        }
        return _pollInferenceJob(jobId, source: 'photo');
      });

  Future<IdentificationResponse> identifyAudio(String filePath) =>
      _guard(() async {
        final req = http.MultipartRequest(
            'POST', _uri('/api/v1/identify/audio/async'));
        if (token != null && token!.isNotEmpty) {
          req.headers['Authorization'] = 'Bearer $token';
        }
        req.files.add(await http.MultipartFile.fromPath('file', filePath));
        final streamed = await _client.send(req);
        final res = await http.Response.fromStream(streamed);
        final body = await _handleResponse(res);
        final jobId = body['job_id']?.toString();
        if (jobId == null || jobId.isEmpty) {
          return IdentificationResponse.fromJson(body);
        }
        return _pollInferenceJob(jobId, source: 'audio');
      });

  Future<List<SightingRecord>> fetchCommunitySightings() => _guard(() async {
        final res =
            await _client.get(_uri('/api/v1/sightings'), headers: _headers());
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final decoded = jsonDecode(res.body) as List<dynamic>;
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(SightingRecord.fromJson)
              .toList();
        }
        await _handleResponse(res);
        return [];
      });

  Future<(SightingRecord, List<Map<String, dynamic>>)> submitSighting({
    required String speciesCode,
    required String source,
    required String locationLabel,
    String? habitatTag,
    String? notes,
    double? latitude,
    double? longitude,
    double? confidence,
  }) =>
      _guard(() async {
        final res = await _client.post(
          _uri('/api/v1/sightings'),
          headers: _headers(),
          body: jsonEncode({
            'species_code': speciesCode,
            'source': source,
            'location_label': locationLabel,
            if (habitatTag != null && habitatTag.isNotEmpty)
              'habitat_tag': habitatTag,
            if (notes != null && notes.isNotEmpty) 'notes': notes,
            if (latitude != null) 'latitude': latitude,
            if (longitude != null) 'longitude': longitude,
            if (confidence != null) 'confidence': confidence,
          }),
        );
        final body = await _handleResponse(res);
        final badges = ((body['newly_awarded_badges'] ?? []) as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .toList();
        return (
          SightingRecord.fromJson(body['sighting'] as Map<String, dynamic>),
          badges,
        );
      });

  Future<ProfileSummary> fetchProfile() => _guard(() async {
        final res =
            await _client.get(_uri('/api/v1/profile'), headers: _headers());
        final body = await _handleResponse(res);
        return ProfileSummary.fromJson(body);
      });

  Future<UserProfile> updateDisplayName(String displayName) => _guard(() async {
        final res = await _client.patch(
          _uri('/api/v1/profile'),
          headers: _headers(),
          body: jsonEncode({'display_name': displayName.trim()}),
        );
        final body = await _handleResponse(res);
        return UserProfile.fromJson(body);
      });
}
