import 'package:flutter/foundation.dart';

/// Konfigurasi global aplikasi SINAU APP.
///
/// Base URL dapat di-override saat build:
///   flutter build apk --dart-define=SJ_BASE_URL=http://192.168.1.10:8000/api
class AppConfig {
  static const String appName = 'SINAU APP';
  static const String appTagline = 'Platform Pembelajaran';

  /// Backend produksi. Dipakai otomatis oleh build `--release`.
  static const String prodBaseUrl = 'https://sinau-app.my.id/api';

  static const String _override = String.fromEnvironment('SJ_BASE_URL');

  /// Google OAuth "Web application" client ID, dipakai sebagai `serverClientId`
  /// agar Android mengembalikan `idToken` yang bisa diverifikasi backend.
  ///
  /// Nilai bawaan = OAuth client web milik proyek Google Cloud `915311225235`
  /// (proyek yang sama dengan client Android/iOS), jadi login Google langsung
  /// aktif tanpa `--dart-define`. Override bila memakai client ID lain:
  ///   flutter build apk --dart-define=SJ_GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com
  static const String googleServerClientId = String.fromEnvironment(
    'SJ_GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '915311225235-kekuops6gtuuu206nq145kfdv0p8e0a3.apps.googleusercontent.com',
  );

  /// Google OAuth iOS client ID.
  ///
  /// Isi saat build iOS:
  ///   flutter build ios --dart-define=SJ_GOOGLE_IOS_CLIENT_ID=xxxx.apps.googleusercontent.com
  static const String googleIosClientId = String.fromEnvironment(
    'SJ_GOOGLE_IOS_CLIENT_ID',
    defaultValue:
        '915311225235-ul669j38pu7nf2gkgip3s82la3hdlk70.apps.googleusercontent.com',
  );

  /// Tampilkan kode/deskripsi mentah kegagalan login Google pada pesan galat.
  ///
  /// Aktifkan hanya untuk build diagnostik:
  ///   flutter build apk --dart-define=SJ_AUTH_DIAGNOSTICS=true
  static const bool showAuthDiagnostics = bool.fromEnvironment(
    'SJ_AUTH_DIAGNOSTICS',
  );

  /// Apakah login Google sudah dikonfigurasi (client ID tersedia).
  static bool get isGoogleSignInConfigured {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return googleIosClientId.isNotEmpty || googleServerClientId.isNotEmpty;
    }
    return googleServerClientId.isNotEmpty;
  }

  /// Base URL backend.
  ///
  /// - Jika di-override lewat `--dart-define=SJ_BASE_URL=...`, nilai itu dipakai.
  /// - Build release selalu menembak [prodBaseUrl], apa pun platformnya.
  /// - Selain itu: emulator Android memakai `10.0.2.2` (alias localhost host),
  ///   web (browser) & desktop memakai `localhost`.
  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (kReleaseMode) return prodBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://localhost:8000/api';
  }

  /// Origin (tanpa /api) untuk membangun URL aset storage.
  static String get origin {
    final uri = Uri.parse(baseUrl);
    final segments = List<String>.from(uri.pathSegments);
    if (segments.isNotEmpty && segments.last == 'api') {
      segments.removeLast();
    }
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      pathSegments: segments,
    ).toString();
  }

  static String resolveUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final uri = Uri.parse(path);
      // Aset disimpan di disk `public` Laravel sehingga path-nya berawalan
      // `/storage/`. URL absolut dari backend memakai `APP_URL`, yang bisa
      // ber-host `localhost` (dev) atau domain lain yang tak dijangkau klien.
      // Selalu layani aset dari host API yang sedang dipakai.
      if (_isLoopbackHost(uri.host) || uri.path.startsWith('/storage/')) {
        final base = Uri.parse(origin);
        return uri
            .replace(
              scheme: base.scheme,
              host: base.host,
              port: base.hasPort ? base.port : null,
            )
            .toString();
      }
      return path;
    }
    if (path.startsWith('/')) return '$origin$path';
    return '$origin/$path';
  }

  static bool _isLoopbackHost(String host) {
    const loopback = {'localhost', '127.0.0.1', '0.0.0.0', '::1', '10.0.2.2'};
    return loopback.contains(host);
  }
}
