import '../core/network/api_client.dart';
import '../models/json_utils.dart';
import '../models/level_materi.dart';
import '../models/soal.dart';
import '../models/topik.dart';

class MateriDetail {
  const MateriDetail({
    required this.level,
    required this.status,
    required this.soal,
    this.pembahasanId,
    this.firstUnfinishedSoalId,
  });

  final LevelMateri level;
  final String status;
  final List<Soal> soal;

  /// Bagian (pembahasan) yang menjadi scope kuis, bila ada.
  final String? pembahasanId;

  /// Soal pertama yang belum lulus untuk siswa ini (alur website).
  final String? firstUnfinishedSoalId;

  factory MateriDetail.fromPayload(Map<String, dynamic> payload) {
    final level = Map<String, dynamic>.from(payload['level_materi'] as Map? ?? {});
    final rawSoal = (payload['soal'] ?? []) as List;
    return MateriDetail(
      level: LevelMateri.fromJson(level),
      status: (payload['status'] ?? 'terkunci').toString(),
      pembahasanId: asIdOrNull(payload['pembahasan_id']),
      firstUnfinishedSoalId: asIdOrNull(payload['first_unfinished_soal_id']),
      soal: rawSoal
          .whereType<Map>()
          .map((e) => Soal.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class MateriService {
  MateriService(this._client);

  final ApiClient _client;

  /// Hierarki tingkat atas: daftar topik beserta ringkasan progres.
  Future<List<Topik>> daftarTopik() async {
    final data = await _client.getJson('/topik');
    final raw = (data['data'] ?? []) as List;
    return raw
        .whereType<Map>()
        .map((e) => Topik.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Detail topik: unit-unit beserta bagian (pembahasan) di dalamnya.
  Future<TopikDetail> detailTopik(String topikId) async {
    final data = await _client.getJson('/topik/$topikId');
    return TopikDetail.fromJson(data);
  }

  Future<List<LevelMateri>> daftarMateri() async {
    final data = await _client.getJson('/materi');
    final raw = (data['data'] ?? []) as List;
    return raw
        .whereType<Map>()
        .map((e) => LevelMateri.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<MateriDetail> detail(String levelMateriId, {String? bagianId}) async {
    final data = await _client.getJson(
      '/materi/$levelMateriId',
      query: {
        'with_kunci': 1,
        if (bagianId != null) 'pembahasan_id': bagianId,
      },
    );
    final payload = Map<String, dynamic>.from(data['data'] as Map? ?? {});
    return MateriDetail.fromPayload(payload);
  }

  Future<void> mulai(String levelMateriId, {String? bagianId}) async {
    await _client.postJson(
      '/materi/$levelMateriId/mulai',
      query: {if (bagianId != null) 'pembahasan_id': bagianId},
    );
  }

  /// Mulai sesi kuis sekaligus mengambil soal + posisi soal pertama yang
  /// belum selesai (menyamai alur website), dalam satu permintaan.
  Future<MateriDetail> mulaiSesi(String levelMateriId, {String? bagianId}) async {
    final data = await _client.postJson(
      '/materi/$levelMateriId/mulai',
      query: {
        'with_kunci': 1,
        if (bagianId != null) 'pembahasan_id': bagianId,
      },
    );
    final payload = Map<String, dynamic>.from(data['data'] as Map? ?? {});
    return MateriDetail.fromPayload(payload);
  }
}
