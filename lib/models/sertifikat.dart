import 'json_utils.dart';

/// Status kelayakan sertifikat per topik (dari `GET /api/topik` dan `GET /api/topik/{id}`).
class TopikSertifikatStatus {
  const TopikSertifikatStatus({
    this.status = statusLocked,
    this.eligible = false,
    this.sudahTerbit = false,
    this.nomorSertifikat,
    this.kodeVerifikasi,
    this.diterbitkanPada,
    this.downloadUrl,
    this.webUrl,
    this.webDownloadUrl,
  });

  static const String statusUnlocked = 'unlocked';
  static const String statusProfileIncomplete = 'profile_incomplete';
  static const String statusLocked = 'locked';

  final String status;
  final bool eligible;
  final bool sudahTerbit;
  final String? nomorSertifikat;
  final String? kodeVerifikasi;
  final String? diterbitkanPada;
  final String? downloadUrl;
  final String? webUrl;
  final String? webDownloadUrl;

  bool get unlocked => status == statusUnlocked;
  bool get profileIncomplete => status == statusProfileIncomplete;
  bool get locked => !unlocked && !profileIncomplete;

  factory TopikSertifikatStatus.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TopikSertifikatStatus();
    return TopikSertifikatStatus(
      status: (json['status'] ?? statusLocked).toString(),
      eligible: json['eligible'] == true,
      sudahTerbit: json['sudah_terbit'] == true,
      nomorSertifikat: json['nomor_sertifikat']?.toString(),
      kodeVerifikasi: json['kode_verifikasi']?.toString(),
      diterbitkanPada: json['diterbitkan_pada']?.toString(),
      downloadUrl: json['download_url']?.toString(),
      webUrl: json['web_url']?.toString(),
      webDownloadUrl: json['web_download_url']?.toString(),
    );
  }
}

/// Snapshot permanen sertifikat topik siswa (dari `GET /api/sertifikat` dan
/// `GET /api/topik/{id}/sertifikat`).
class SertifikatSiswa {
  const SertifikatSiswa({
    required this.id,
    required this.topikId,
    required this.nomorSertifikat,
    required this.kodeVerifikasi,
    required this.namaSiswa,
    this.nis,
    this.kelas,
    required this.namaTopik,
    this.urutanTopik = 0,
    this.totalUnit = 0,
    this.totalSoal = 0,
    this.rataSkor = 0,
    this.diterbitkanPada,
    this.penerbit = 'SINAU APP',
    this.downloadUrl,
  });

  final String id;
  final String topikId;
  final String nomorSertifikat;
  final String kodeVerifikasi;
  final String namaSiswa;
  final String? nis;
  final String? kelas;
  final String namaTopik;
  final int urutanTopik;
  final int totalUnit;
  final int totalSoal;
  final int rataSkor;
  final String? diterbitkanPada;
  final String penerbit;
  final String? downloadUrl;

  String get tanggalTerbitFormatted {
    if (diterbitkanPada == null || diterbitkanPada!.isEmpty) return '-';
    final parsed = DateTime.tryParse(diterbitkanPada!);
    if (parsed == null) return diterbitkanPada!;
    final local = parsed.toLocal();
    const bulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${local.day} ${bulan[local.month - 1]} ${local.year}';
  }

  String get suggestedFilename {
    final nomorAman = nomorSertifikat
        .replaceAll(RegExp(r'[^A-Za-z0-9\-]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final topikSlug = namaTopik
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final n = nomorAman.isEmpty ? 'sertifikat' : nomorAman;
    final t = topikSlug.isEmpty ? 'topik' : topikSlug;
    return 'Sertifikat-$n-$t.pdf';
  }

  factory SertifikatSiswa.fromJson(Map<String, dynamic> json) {
    return SertifikatSiswa(
      id: asId(json['id']),
      topikId: asId(json['topik_id']),
      nomorSertifikat: (json['nomor_sertifikat'] ?? '').toString(),
      kodeVerifikasi: (json['kode_verifikasi'] ?? '').toString(),
      namaSiswa: (json['nama_siswa'] ?? 'Siswa').toString(),
      nis: json['nis']?.toString(),
      kelas: json['kelas']?.toString(),
      namaTopik: (json['nama_topik'] ?? '').toString(),
      urutanTopik: asInt(json['urutan_topik']),
      totalUnit: asInt(json['total_unit']),
      totalSoal: asInt(json['total_soal']),
      rataSkor: asInt(json['rata_skor']),
      diterbitkanPada: json['diterbitkan_pada']?.toString(),
      penerbit: (json['penerbit'] ?? 'SINAU APP').toString(),
      downloadUrl: json['download_url']?.toString(),
    );
  }
}
