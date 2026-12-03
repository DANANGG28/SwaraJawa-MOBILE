import 'json_utils.dart';
import 'level_materi.dart';
import 'sertifikat.dart';

/// Topik — tingkat teratas kurikulum (dapat berisi banyak unit).
class Topik {
  const Topik({
    required this.id,
    required this.nama,
    this.deskripsi,
    this.urutan = 0,
    this.totalUnit = 0,
    this.unitSelesai = 0,
    this.totalSoal = 0,
    this.lulusCount = 0,
    this.persen = 0,
    this.rataSkor = 0,
    this.status = 'anyar',
    this.sertifikat = const TopikSertifikatStatus(),
  });

  final String id;
  final String nama;
  final String? deskripsi;
  final int urutan;
  final int totalUnit;
  final int unitSelesai;
  final int totalSoal;
  final int lulusCount;
  final int persen;
  final int rataSkor;
  final String status;
  final TopikSertifikatStatus sertifikat;

  bool get selesai => status == 'selesai';
  bool get berjalan => status == 'berjalan';
  bool get anyar => status == 'anyar';

  factory Topik.fromJson(Map<String, dynamic> json) {
    final rawSertif = json['sertifikat'] is Map
        ? Map<String, dynamic>.from(json['sertifikat'] as Map)
        : null;
    return Topik(
      id: asId(json['id']),
      nama: (json['nama'] ?? '').toString(),
      deskripsi: json['deskripsi']?.toString(),
      urutan: asInt(json['urutan']),
      totalUnit: asInt(json['total_unit']),
      unitSelesai: asInt(json['unit_selesai']),
      totalSoal: asInt(json['total_soal']),
      lulusCount: asInt(json['lulus_count']),
      persen: asInt(json['persen']),
      rataSkor: asInt(json['rata_skor']),
      status: (json['status'] ?? 'anyar').toString(),
      sertifikat: TopikSertifikatStatus.fromJson(rawSertif),
    );
  }
}

/// Satu topik beserta daftar unit (yang di dalamnya memuat bagian).
class TopikDetail {
  const TopikDetail({
    required this.topik,
    required this.units,
    this.sertifikat = const TopikSertifikatStatus(),
  });

  final Topik topik;
  final List<LevelMateri> units;
  final TopikSertifikatStatus sertifikat;

  factory TopikDetail.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final rawTopik = data['topik'] is Map
        ? Map<String, dynamic>.from(data['topik'] as Map)
        : <String, dynamic>{};
    final rawSertif = data['sertifikat'] is Map
        ? Map<String, dynamic>.from(data['sertifikat'] as Map)
        : null;
    final rawUnits = (data['units'] is List) ? data['units'] as List : const [];
    return TopikDetail(
      topik: Topik.fromJson(rawTopik),
      sertifikat: TopikSertifikatStatus.fromJson(rawSertif),
      units: rawUnits
          .whereType<Map>()
          .map((e) => LevelMateri.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
