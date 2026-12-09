import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:medusa_admin/src/core/constants/strings.dart';
import 'package:medusa_admin/src/core/di/medusa_admin_di.dart';
import 'package:medusa_admin/src/features/auth/data/service/auth_preference_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide MultipartFile;

class PlatformMediaAsset {
  const PlatformMediaAsset({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.provider,
    required this.status,
    required this.isFeatured,
    this.playbackUrl,
    this.mp4Url,
    this.hlsUrl,
    this.thumbnailUrl,
    this.title,
    this.originalFilename,
    this.durationSeconds,
    this.sizeBytes,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String provider;
  final String status;
  final bool isFeatured;
  final String? playbackUrl;
  final String? mp4Url;
  final String? hlsUrl;
  final String? thumbnailUrl;
  final String? title;
  final String? originalFilename;
  final num? durationSeconds;
  final int? sizeBytes;

  String? get bestPlayableUrl =>
      (mp4Url != null && mp4Url!.isNotEmpty)
          ? mp4Url
          : (playbackUrl != null && playbackUrl!.isNotEmpty)
              ? playbackUrl
              : hlsUrl;

  factory PlatformMediaAsset.fromJson(Map<String, dynamic> json) {
    return PlatformMediaAsset(
      id: (json['id'] ?? '').toString(),
      entityType: (json['entity_type'] ?? 'general').toString(),
      entityId: (json['entity_id'] ?? '').toString(),
      provider: (json['provider'] ?? 'supabase').toString(),
      status: (json['status'] ?? 'ready').toString(),
      isFeatured: json['is_featured'] == true,
      playbackUrl: json['playback_url']?.toString(),
      mp4Url: json['mp4_url']?.toString(),
      hlsUrl: json['hls_url']?.toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      title: json['title']?.toString(),
      originalFilename: json['original_filename']?.toString(),
      durationSeconds: json['duration_seconds'] is num
          ? json['duration_seconds'] as num
          : num.tryParse(json['duration_seconds']?.toString() ?? ''),
      sizeBytes: json['size_bytes'] is int
          ? json['size_bytes'] as int
          : int.tryParse(json['size_bytes']?.toString() ?? ''),
    );
  }
}

class MediaPipelineService {
  MediaPipelineService._();

  static String get _baseUrl {
    final configured = AuthPreferenceService.baseUrlGetter?.trim();
    final raw = (configured != null && configured.isNotEmpty)
        ? configured
        : AppConstants.baseUrl;
    return raw.replaceAll(RegExp(r'/+$'), '');
  }

  static Dio _createAdminDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'application/json'},
      ),
    );
    dio.interceptors.add(MedusaAdminDi.authInterceptor);
    return dio;
  }

  static Map<String, dynamic> _portalIdentityHeaders() {
    final headers = <String, dynamic>{};
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session?.accessToken != null && session!.accessToken.isNotEmpty) {
        headers['sb-access-token'] = session.accessToken;
      }
      final email = AuthPreferenceService.email ??
          Supabase.instance.client.auth.currentUser?.email;
      if (email != null && email.trim().isNotEmpty) {
        headers['x-user-email'] = email.trim();
      }
    } catch (_) {}
    return headers;
  }

  static String _inferMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.m4v')) return 'video/x-m4v';
    if (lower.endsWith('.3gp') || lower.endsWith('.3gpp')) return 'video/3gpp';
    if (lower.endsWith('.ogv') || lower.endsWith('.ogg')) return 'video/ogg';
    return 'video/mp4';
  }

  static Future<List<PlatformMediaAsset>> fetchVideos({
    required String entityType,
    required String entityId,
  }) async {
    final dio = _createAdminDio();
    final res = await dio.get<Map<String, dynamic>>(
      '/admin/media',
      queryParameters: {
        'entity_type': entityType,
        'entity_id': entityId,
      },
      options: Options(headers: _portalIdentityHeaders()),
    );

    final list = (res.data?['assets'] as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((row) => PlatformMediaAsset.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Future<PlatformMediaAsset> uploadVideo({
    required File file,
    required String entityType,
    required String entityId,
    String? title,
    void Function(double progress)? onProgress,
    void Function(String stage)? onStage,
  }) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final sizeBytes = await file.length();
    final mimeType = _inferMimeType(filename);

    onStage?.call('Creating secure upload session...');
    final adminDio = _createAdminDio();
    final sessionRes = await adminDio.post<Map<String, dynamic>>(
      '/admin/media/upload-session',
      data: {
        'entity_type': entityType,
        'entity_id': entityId,
        'filename': filename,
        'mime_type': mimeType,
        'size_bytes': sizeBytes,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        'include_poster': false,
      },
      options: Options(headers: _portalIdentityHeaders()),
    );

    final data = sessionRes.data ?? {};
    final assetMap = data['asset'] as Map?;
    final uploadMap = data['upload'] as Map?;
    if (assetMap == null || uploadMap == null) {
      throw Exception(
        data['message']?.toString() ?? 'Could not create video upload session.',
      );
    }

    final assetId = assetMap['id'].toString();
    final uploadUrl = uploadMap['uploadUrl'].toString();
    final uploadMethod = (uploadMap['uploadMethod'] ?? 'signed_put').toString();
    final provider = (uploadMap['provider'] ?? 'supabase').toString();
    final rawHeaders = (uploadMap['headers'] as Map?) ?? {};
    final uploadHeaders = <String, dynamic>{
      for (final entry in rawHeaders.entries)
        entry.key.toString(): entry.value,
    };

    onStage?.call('Uploading video to ${provider.replaceAll('_', ' ')}...');

    // Bare Dio instance so Medusa auth headers never leak to external signed upload URLs
    final directDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(minutes: 10),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );

    try {
      if (uploadMethod == 'multipart_post') {
        final formData = FormData.fromMap({
          'file': await MultipartFile.fromFile(file.path, filename: filename),
        });
        await directDio.post(
          uploadUrl,
          data: formData,
          options: Options(headers: uploadHeaders),
          onSendProgress: (sent, total) {
            final denom = total > 0 ? total : sizeBytes;
            if (denom > 0) {
              onProgress?.call((sent / denom).clamp(0.0, 1.0));
            }
          },
        );
      } else {
        uploadHeaders.putIfAbsent('Content-Type', () => mimeType);
        uploadHeaders['Content-Length'] = sizeBytes;
        await directDio.put(
          uploadUrl,
          data: file.openRead(),
          options: Options(
            headers: uploadHeaders,
            contentType: mimeType,
          ),
          onSendProgress: (sent, total) {
            final denom = total > 0 ? total : sizeBytes;
            if (denom > 0) {
              onProgress?.call((sent / denom).clamp(0.0, 1.0));
            }
          },
        );
      }
    } catch (err) {
      debugPrint('Direct video upload failed: $err');
      // Clean up pending DB record on failed direct upload
      await deleteVideo(assetId).catchError((_) => false);
      rethrow;
    }

    onStage?.call('Finalizing video & syncing storefront...');
    final completeRes = await adminDio.post<Map<String, dynamic>>(
      '/admin/media/$assetId/complete',
      data: {
        'size_bytes': sizeBytes,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      },
      options: Options(headers: _portalIdentityHeaders()),
    );

    final completed = completeRes.data?['asset'] as Map?;
    if (completed == null) {
      throw Exception('Video uploaded, but finalization did not return an asset.');
    }
    return PlatformMediaAsset.fromJson(Map<String, dynamic>.from(completed));
  }

  static Future<PlatformMediaAsset?> updateVideo(
    String assetId, {
    String? title,
    bool? isFeatured,
  }) async {
    final dio = _createAdminDio();
    final res = await dio.patch<Map<String, dynamic>>(
      '/admin/media/$assetId',
      data: {
        if (title != null) 'title': title,
        if (isFeatured != null) 'is_featured': isFeatured,
      },
      options: Options(headers: _portalIdentityHeaders()),
    );
    final map = res.data?['asset'] as Map?;
    return map != null
        ? PlatformMediaAsset.fromJson(Map<String, dynamic>.from(map))
        : null;
  }

  static Future<bool> deleteVideo(String assetId) async {
    final dio = _createAdminDio();
    final res = await dio.delete(
      '/admin/media/$assetId',
      options: Options(headers: _portalIdentityHeaders()),
    );
    return (res.statusCode ?? 500) < 300;
  }

  static String formatBytes(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String formatProvider(String provider) {
    switch (provider) {
      case 'cloudflare_stream':
        return 'Cloudflare Stream';
      case 'mux':
        return 'Mux HLS';
      default:
        return 'Supabase Video';
    }
  }
}
