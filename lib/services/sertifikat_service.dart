import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/sertifikat.dart';

/// Galat khusus saat siswa belum memenuhi syarat sertifikat topik (403 / 422).
class SertifikatIneligibleException extends ApiException {
  SertifikatIneligibleException(
    super.message, {
    required this.reason,
    super.statusCode,
    super.errors,
  });

  final String reason;

  bool get isProfileIncomplete =>
      reason == TopikSertifikatStatus.statusProfileIncomplete;

  bool get isLocked => reason == TopikSertifikatStatus.statusLocked;
}

class SertifikatPdfFile {
  const SertifikatPdfFile({
    required this.bytes,
    required this.filename,
  });

  final Uint8List bytes;
  final String filename;
}

class SertifikatService {
  SertifikatService(this._client);

  final ApiClient _client;

  /// Daftar seluruh sertifikat topik yang telah diraih siswa login (`GET /api/sertifikat`).
  Future<List<SertifikatSiswa>> daftar() async {
    final data = await _client.getJson('/sertifikat');
    final raw = (data['data'] ?? []) as List;
    return raw
        .whereType<Map>()
        .map((e) => SertifikatSiswa.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Cek kelayakan dan terbitkan/ambil metadata sertifikat untuk satu topik
  /// (`GET /api/topik/{topik}/sertifikat`).
  Future<SertifikatSiswa> ambilUntukTopik(String topikId) async {
    try {
      final res = await _client.dio.get('/topik/$topikId/sertifikat');
      final body = res.data is Map<String, dynamic>
          ? res.data as Map<String, dynamic>
          : (res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{});
      final payload = body['data'] is Map
          ? Map<String, dynamic>.from(body['data'] as Map)
          : body;
      return SertifikatSiswa.fromJson(payload);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// Unduh binary PDF (A4 Landscape) langsung dari memori backend Laravel
  /// (`GET /api/topik/{topik}/sertifikat/download`).
  Future<SertifikatPdfFile> unduhPdf(
    String topikId, {
    String? fallbackFilename,
  }) async {
    try {
      final res = await _client.dio.get<List<int>>(
        '/topik/$topikId/sertifikat/download',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Accept': 'application/pdf'},
        ),
      );
      final bytes = Uint8List.fromList(res.data ?? const <int>[]);
      if (bytes.isEmpty) {
        throw ApiException('File PDF sertifikat kosong dari server.');
      }
      final disposition = res.headers.value('content-disposition');
      final filename = _parseFilename(disposition) ??
          fallbackFilename ??
          'Sertifikat-Topik-$topikId.pdf';
      return SertifikatPdfFile(bytes: bytes, filename: filename);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  ApiException _mapDioException(DioException e) {
    final res = e.response;
    if (res != null) {
      Map<String, dynamic>? body;
      final data = res.data;
      if (data is Map) {
        body = Map<String, dynamic>.from(data);
      } else if (data is List<int> && data.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(data));
          if (decoded is Map) {
            body = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {
          // Abaikan bila bukan JSON.
        }
      }

      if (body != null && body['reason'] != null) {
        final reason = body['reason'].toString();
        final message = (body['message'] ?? 'Sertifikat belum dapat diakses.').toString();
        return SertifikatIneligibleException(
          message,
          reason: reason,
          statusCode: res.statusCode,
        );
      }
    }
    return ApiException.fromDio(e);
  }

  static String? _parseFilename(String? disposition) {
    if (disposition == null || disposition.isEmpty) return null;

    final utf8Match = RegExp(r"filename\*\s*=\s*UTF-8''([^;\r\n]+)", caseSensitive: false)
        .firstMatch(disposition);
    if (utf8Match != null) {
      final decoded = Uri.decodeFull(utf8Match.group(1)!.trim());
      if (decoded.isNotEmpty) return _sanitizeFilename(decoded);
    }

    final quotedMatch = RegExp(r'filename\s*=\s*"([^"]+)"', caseSensitive: false)
        .firstMatch(disposition);
    if (quotedMatch != null && quotedMatch.group(1)!.trim().isNotEmpty) {
      return _sanitizeFilename(quotedMatch.group(1)!.trim());
    }

    final plainMatch = RegExp(r'filename\s*=\s*([^;\r\n]+)', caseSensitive: false)
        .firstMatch(disposition);
    if (plainMatch != null && plainMatch.group(1)!.trim().isNotEmpty) {
      return _sanitizeFilename(plainMatch.group(1)!.trim());
    }
    return null;
  }

  static String _sanitizeFilename(String raw) {
    final base = raw.split(RegExp(r'[/\\]')).last.trim();
    return base.isEmpty ? 'sertifikat.pdf' : base;
  }
}
