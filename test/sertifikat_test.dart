import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sjmobile/core/theme/app_theme.dart';
import 'package:sjmobile/models/sertifikat.dart';
import 'package:sjmobile/models/siswa.dart';
import 'package:sjmobile/models/topik.dart';
import 'package:sjmobile/screens/home/topik_list_screen.dart';
import 'package:sjmobile/screens/sertifikat/sertifikat_detail_screen.dart';
import 'package:sjmobile/state/app_state.dart';

void main() {
  group('Model Sertifikat & Topik', () {
    test('Topik.fromJson dan TopikDetail.fromJson memetakan status sertifikat Laravel', () {
      final topik = Topik.fromJson({
        'id': '01a23456-7890-7abc-8def-0123456789a1',
        'nama': 'Basa Saben Dina',
        'deskripsi': 'Unggah-ungguh dasar',
        'urutan': 1,
        'total_unit': 2,
        'unit_selesai': 2,
        'total_soal': 10,
        'lulus_count': 10,
        'persen': 100,
        'rata_skor': 92,
        'status': 'selesai',
        'sertifikat': {
          'status': 'unlocked',
          'eligible': true,
          'sudah_terbit': true,
          'nomor_sertifikat': 'SINAU/2026/T01/00001',
          'kode_verifikasi': '9d8a2a71-3d12-4a45-8b10-1f2e3d4c5b6a',
          'diterbitkan_pada': '2026-11-28T10:30:00+00:00',
          'download_url': 'http://localhost:8000/api/topik/1/sertifikat/download',
        },
      });

      expect(topik.rataSkor, 92);
      expect(topik.sertifikat.unlocked, isTrue);
      expect(topik.sertifikat.sudahTerbit, isTrue);
      expect(topik.sertifikat.nomorSertifikat, 'SINAU/2026/T01/00001');

      final detail = TopikDetail.fromJson({
        'data': {
          'topik': {'id': '01a23456-7890-7abc-8def-0123456789b2', 'nama': 'Aksara Jawa', 'urutan': 2},
          'sertifikat': {'status': 'profile_incomplete', 'eligible': false},
          'units': [],
        },
      });
      expect(detail.topik.id, '01a23456-7890-7abc-8def-0123456789b2');
      expect(detail.sertifikat.profileIncomplete, isTrue);
    });

    test('SertifikatSiswa memformat tanggal & nama file PDF dengan benar', () {
      final s = SertifikatSiswa.fromJson({
        'id': '01a23456-7890-7abc-8def-0123456789c1',
        'topik_id': '01a23456-7890-7abc-8def-0123456789a1',
        'nomor_sertifikat': 'SINAU/2026/T01/00001',
        'kode_verifikasi': '9d8a2a71-3d12-4a45-8b10-1f2e3d4c5b6a',
        'nama_siswa': 'Siti Rahayu',
        'nis': '20260001',
        'kelas': '7A',
        'nama_topik': 'Basa Saben Dina',
        'urutan_topik': 1,
        'total_unit': 2,
        'total_soal': 10,
        'rata_skor': 92,
        'diterbitkan_pada': '2026-11-28T10:30:00Z',
        'penerbit': 'SINAU APP',
      });

      expect(s.suggestedFilename, 'Sertifikat-SINAU-2026-T01-00001-basa-saben-dina.pdf');
      expect(s.tanggalTerbitFormatted, contains('2026'));
      expect(s.tanggalTerbitFormatted, contains('November'));
    });

    test('Siswa.profilBelumLengkap mendeteksi NIS placeholder Google Auth', () {
      const lengkap = Siswa(id: 'sw1', namaLengkap: 'Budi', nis: '2026001', kelas: '7A');
      const placeholder = Siswa(id: 'sw2', namaLengkap: 'Budi', nis: 'G999abc', kelas: '7A');
      const kelasKosong = Siswa(id: 'sw3', namaLengkap: 'Budi', nis: '2026001', kelas: '');

      expect(lengkap.profilBelumLengkap, isFalse);
      expect(placeholder.profilBelumLengkap, isTrue);
      expect(kelasKosong.profilBelumLengkap, isTrue);
    });
  });

  group('Widget Sertifikat', () {
    testWidgets('TopikListContent menampilkan tiga status sertifikat dari backend', (tester) async {
      final appState = AppState();
      final topiks = [
        const Topik(
          id: 'tp1',
          nama: 'Basa Saben Dina',
          urutan: 1,
          totalUnit: 2,
          totalSoal: 10,
          lulusCount: 10,
          persen: 100,
          status: 'selesai',
          sertifikat: TopikSertifikatStatus(
            status: TopikSertifikatStatus.statusUnlocked,
            eligible: true,
            sudahTerbit: true,
            nomorSertifikat: 'SINAU/2026/T01/00001',
          ),
        ),
        const Topik(
          id: 'tp2',
          nama: 'Aksara Nglegena',
          urutan: 2,
          totalUnit: 1,
          totalSoal: 5,
          lulusCount: 5,
          persen: 100,
          status: 'selesai',
          sertifikat: TopikSertifikatStatus(
            status: TopikSertifikatStatus.statusProfileIncomplete,
          ),
        ),
        const Topik(
          id: 'tp3',
          nama: 'Paribasan',
          urutan: 3,
          totalUnit: 2,
          totalSoal: 8,
          lulusCount: 2,
          persen: 25,
          status: 'berjalan',
          sertifikat: TopikSertifikatStatus(
            status: TopikSertifikatStatus.statusLocked,
          ),
        ),
      ];

      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: TopikListContent(topiks: topiks, activeId: 'tp1'),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Lihat & Download Sertifikat'), findsOneWidget);
      expect(find.text('Terbit: SINAU/2026/T01/00001'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Lengkapi NIS & Kelas untuk Unduh Sertifikat'),
        200,
      );
      expect(find.text('Lengkapi NIS & Kelas untuk Unduh Sertifikat'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Download Sertifikat (Terkunci)'),
        200,
      );
      expect(find.text('Download Sertifikat (Terkunci)'), findsOneWidget);
    });

    const sampleSertifikat = SertifikatSiswa(
      id: 'st1',
      topikId: 'tp1',
      nomorSertifikat: 'SINAU/2026/T01/00001',
      kodeVerifikasi: '9d8a2a71-3d12-4a45-8b10-1f2e3d4c5b6a',
      namaSiswa: 'Siti Rahayu',
      nis: '20260001',
      kelas: '7A',
      namaTopik: 'Basa Saben Dina',
      urutanTopik: 1,
      totalUnit: 2,
      totalSoal: 10,
      rataSkor: 92,
      diterbitkanPada: '2026-11-28T10:30:00Z',
    );

    Future<void> pumpDetailScreen(WidgetTester tester) async {
      final appState = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SertifikatDetailScreen(
              topikId: 'tp1',
              initialSertifikat: sampleSertifikat,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('SertifikatDetailScreen merender pratinjau sertifikat lengkap', (tester) async {
      await pumpDetailScreen(tester);

      expect(find.text('Sertifikat Penyelesaian'), findsOneWidget);
      expect(find.text('Selamat, Siti Rahayu!'), findsOneWidget);
      expect(find.text('SINAU/2026/T01/00001'), findsOneWidget);
      expect(find.text('Siti Rahayu'), findsOneWidget);
      expect(find.text('NIS 20260001 • Kelas 7A'), findsOneWidget);
      expect(find.text('Basa Saben Dina'), findsOneWidget);
      expect(find.text('92 / 100'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Download Sertifikat (PDF)'),
        200,
      );
      expect(find.text('Download Sertifikat (PDF)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Salin Nomor Sertifikat'),
        200,
      );
      expect(find.text('Salin Nomor Sertifikat'), findsOneWidget);
    });

    testWidgets('Pratinjau sertifikat mengikuti rasio A4 landscape PDF pada layar ponsel', (tester) async {
      // Lebar 460px memberi ruang cukup bagi label SjButton di font uji Ahem,
      // sekaligus memverifikasi kartu pratinjau diskalakan turun dari ukuran A4 (842px).
      tester.view.physicalSize = const Size(460, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpDetailScreen(tester);

      final aspect = tester.getSize(
        find.descendant(
          of: find.byType(SertifikatDetailScreen),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(aspect.width, lessThan(842.0));
      expect(aspect.width, greaterThan(aspect.height));
      expect(aspect.width / aspect.height, closeTo(297 / 210, 0.02));
      expect(tester.takeException(), isNull);
    });
  });
}
