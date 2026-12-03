import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sjmobile/core/network/api_client.dart';
import 'package:sjmobile/models/sertifikat.dart';
import 'package:sjmobile/models/soal.dart';
import 'package:sjmobile/models/topik.dart';
import 'package:sjmobile/services/materi_service.dart';

/// Backend memakai UUIDv7 untuk semua `id`/`*_id` (API_DOCUMENTATION §1.4).
/// Regresi: id dulu di-parse `asInt` sehingga menjadi 0 dan seluruh request
/// menembak `/topik/0`.
const _topikId = '01a23456-7890-7abc-8def-0123456789a1';
const _unitId = '01a23456-7890-7abc-8def-0123456789c1';
const _soalId = '01a23456-7890-7abc-8def-0123456789e1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // TokenStorage membaca secure storage di setiap request; channel-nya tidak
  // ada di environment test.
  const secureChannel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, (call) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureChannel, null);
  });

  test('Topik & unit mempertahankan id UUID apa adanya', () {
    final topik = Topik.fromJson({'id': _topikId, 'nama': 'Basa Saben Dina'});
    expect(topik.id, _topikId);

    final detail = TopikDetail.fromJson({
      'data': {
        'topik': {'id': _topikId, 'nama': 'Basa Saben Dina'},
        'units': [
          {
            'id': _unitId,
            'topik_id': _topikId,
            'nama_materi': 'Dasar',
            'pembahasan': [
              {'id': '01a23456-7890-7abc-8def-0123456789b1', 'nama': 'Salam'},
            ],
          },
        ],
      },
    });
    expect(detail.units.single.id, _unitId);
    expect(detail.units.single.topikId, _topikId);
    expect(detail.units.single.pembahasan.single.id, '01a23456-7890-7abc-8def-0123456789b1');
  });

  test('Soal & sertifikat mempertahankan id UUID', () {
    final soal = Soal.fromJson({
      'id': _soalId,
      'tipe_soal': 'pilihan_ganda',
      'pertanyaan': 'Salam nalika esuk?',
      'level_materi_id': _unitId,
      'pembahasan_id': '01a23456-7890-7abc-8def-0123456789b1',
    });
    expect(soal.id, _soalId);
    expect(soal.levelMateriId, _unitId);
    expect(soal.pembahasanId, '01a23456-7890-7abc-8def-0123456789b1');

    final sertifikat = SertifikatSiswa.fromJson({
      'id': '01a23456-7890-7abc-8def-0123456789f1',
      'topik_id': _topikId,
      'nomor_sertifikat': 'SINAU/2026/T01/00001',
      'kode_verifikasi': '9d8a2a71-3d12-4a45-8b10-1f2e3d4c5b6a',
      'nama_siswa': 'Siti Rahayu',
      'nama_topik': 'Basa Saben Dina',
    });
    expect(sertifikat.topikId, _topikId);
  });

  test('detailTopik memakai id UUID utuh pada URL', () async {
    final dio = ApiClient.instance.dio;
    String? requestedPath;
    final interceptor = InterceptorsWrapper(
      onRequest: (options, handler) {
        requestedPath = options.path;
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: jsonDecode(
              '{"data":{"topik":{"id":"$_topikId","nama":"Basa Saben Dina"},"units":[]}}',
            ),
          ),
        );
      },
    );
    dio.interceptors.add(interceptor);
    addTearDown(() => dio.interceptors.remove(interceptor));

    final detail = await MateriService(ApiClient.instance).detailTopik(_topikId);
    expect(requestedPath, '/topik/$_topikId');
    expect(detail.topik.id, _topikId);
  });
}
