import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/files/sertifikat_pdf_exporter.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_shadows.dart';
import '../../models/sertifikat.dart';
import '../../services/sertifikat_service.dart';
import '../../state/app_state.dart';
import '../../widgets/sj_widgets.dart';
import '../profile/edit_profile_screen.dart';

/// Halaman ucapan selamat, pratinjau sertifikat, dan unduh PDF A4 Landscape
/// (selaras `sertifikat/download-sertificate.blade.php` di backend Laravel).
class SertifikatDetailScreen extends StatefulWidget {
  const SertifikatDetailScreen({
    super.key,
    required this.topikId,
    this.topikNama,
    this.topikUrutan,
    this.initialSertifikat,
  });

  final String topikId;
  final String? topikNama;
  final int? topikUrutan;
  final SertifikatSiswa? initialSertifikat;

  @override
  State<SertifikatDetailScreen> createState() => _SertifikatDetailScreenState();
}

class _SertifikatDetailScreenState extends State<SertifikatDetailScreen> {
  static const double _pdfWidth = 842.0;
  static const double _pdfHeight = 595.35; // Proporsi A4 Landscape (297:210)

  SertifikatSiswa? _sertifikat;
  bool _loading = true;
  String? _error;
  String? _errorReason;
  bool _downloading = false;
  SavedPdfResult? _lastSaved;

  @override
  void initState() {
    super.initState();
    if (widget.initialSertifikat != null) {
      _sertifikat = widget.initialSertifikat;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _errorReason = null;
    });
    try {
      final res =
          await context.read<AppState>().sertifikat.ambilUntukTopik(widget.topikId);
      if (!mounted) return;
      setState(() {
        _sertifikat = res;
        _loading = false;
      });
    } on SertifikatIneligibleException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _errorReason = e.reason;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat data sertifikat.';
        _loading = false;
      });
    }
  }

  Future<void> _downloadPdf() async {
    final s = _sertifikat;
    if (s == null || _downloading) return;

    setState(() => _downloading = true);
    try {
      final pdf = await context.read<AppState>().sertifikat.unduhPdf(
            s.topikId,
            fallbackFilename: s.suggestedFilename,
          );
      final saved = await SertifikatPdfExporter.save(pdf.bytes, pdf.filename);
      if (!mounted) return;
      setState(() => _lastSaved = saved);

      if (saved.openedInBrowser) {
        _snack('Mengunduh ${saved.locationLabel}');
      } else {
        final opened = await SertifikatPdfExporter.open(saved);
        if (!mounted) return;
        _snack(
          opened
              ? 'Sertifikat disimpan di ${saved.locationLabel}'
              : 'Tersimpan di ${saved.locationLabel}',
        );
      }
    } on SertifikatIneligibleException catch (e) {
      if (!mounted) return;
      if (e.isProfileIncomplete) {
        await _openEditProfile();
      } else {
        _snack(e.message);
      }
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Gagal mengunduh sertifikat PDF.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _openEditProfile() async {
    final appState = context.read<AppState>();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    await appState.refreshSiswa();
    if (mounted) await _load();
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    _snack('$label disalin ke clipboard.');
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _sertifikat;
    final urutan = s?.urutanTopik ?? widget.topikUrutan;
    final namaTopik = s?.namaTopik ?? widget.topikNama;
    final subtitle = (urutan != null && namaTopik != null && namaTopik.isNotEmpty)
        ? 'Bagian $urutan — $namaTopik'
        : (namaTopik ?? 'Sertifikat Topik');

    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Symbols.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.of(context).pop(s != null),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sertifikat Penyelesaian',
              style: AppFonts.nunito(
                size: 16,
                weight: FontWeight.w900,
                color: AppColors.onSurface,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.nunito(
                size: 12,
                weight: FontWeight.w700,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(s),
      ),
    );
  }

  Widget _buildBody(SertifikatSiswa? s) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary600),
      );
    }

    if (_error != null || s == null) {
      return _errorState();
    }

    return RefreshIndicator(
      color: AppColors.primary600,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _congratsCard(s),
          const SizedBox(height: 16),
          _previewCard(s),
          const SizedBox(height: 18),
          SjButton(
            label: _downloading
                ? 'Mengunduh PDF...'
                : 'Download Sertifikat (PDF)',
            icon: Symbols.download,
            backgroundColor: AppColors.green500,
            loading: _downloading,
            onPressed: _downloadPdf,
          ),
          if (_lastSaved != null && !_lastSaved!.openedInBrowser) ...[
            const SizedBox(height: 12),
            _savedActionsCard(_lastSaved!, s),
          ],
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _copyText(s.nomorSertifikat, 'Nomor sertifikat'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.gray200, width: 2),
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Symbols.content_copy, size: 18),
            label: Text(
              'Salin Nomor Sertifikat',
              style: AppFonts.nunito(
                size: 13,
                weight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    final incomplete =
        _errorReason == TopikSertifikatStatus.statusProfileIncomplete;
    final locked = _errorReason == TopikSertifikatStatus.statusLocked;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SjCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: incomplete
                      ? const Color(0xFFFEF3C7)
                      : (locked ? AppColors.gray100 : AppColors.errorContainer),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  incomplete
                      ? Symbols.assignment_ind
                      : (locked ? Symbols.lock : Symbols.error_outline),
                  size: 28,
                  color: incomplete
                      ? const Color(0xFFB45309)
                      : (locked ? AppColors.gray500 : AppColors.error),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                incomplete
                    ? 'Data Diri Belum Lengkap'
                    : (locked
                        ? 'Sertifikat Masih Terkunci'
                        : 'Gagal Memuat Sertifikat'),
                textAlign: TextAlign.center,
                style: AppFonts.nunito(size: 18, weight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                _error ?? 'Sertifikat belum tersedia.',
                textAlign: TextAlign.center,
                style: AppFonts.nunito(
                  size: 13,
                  weight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              if (incomplete)
                SjButton(
                  label: 'Lengkapi NIS & Kelas',
                  icon: Symbols.edit_square,
                  backgroundColor: const Color(0xFFD97706),
                  onPressed: _openEditProfile,
                )
              else if (locked)
                SjButton(
                  label: 'Kembali',
                  icon: Symbols.arrow_back,
                  onPressed: () => Navigator.of(context).pop(false),
                )
              else
                SjButton(
                  label: 'Coba Lagi',
                  icon: Symbols.refresh,
                  onPressed: _load,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _congratsCard(SertifikatSiswa s) {
    return SjCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.green500.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Symbols.workspace_premium,
              size: 28,
              color: Color(0xFF368B52),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOPIK SELESAI 100%',
                  style: AppFonts.nunito(
                    size: 11,
                    weight: FontWeight.w900,
                    color: const Color(0xFF368B52),
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Selamat, ${s.namaSiswa}!',
                  style: AppFonts.nunito(
                    size: 18,
                    weight: FontWeight.w900,
                    color: AppColors.onSurface,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 5),
                Text.rich(
                  TextSpan(
                    style: AppFonts.nunito(
                      size: 13,
                      weight: FontWeight.w700,
                      color: AppColors.onSurfaceVariant,
                      height: 1.4,
                    ),
                    children: [
                      const TextSpan(
                        text: 'Kamu telah menuntaskan seluruh materi dan evaluasi kuis pada ',
                      ),
                      TextSpan(
                        text: 'Bagian ${s.urutanTopik} — ${s.namaTopik}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      const TextSpan(text: ' dengan rata-rata skor '),
                      TextSpan(
                        text: '${s.rataSkor}/100',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.brand600,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewCard(SertifikatSiswa s) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gray200, width: 2),
            boxShadow: AppShadows.card,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: _pdfWidth / _pdfHeight,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: _pdfWidth,
                  height: _pdfHeight,
                  child: _pdfSheet(s),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pdfSheet(SertifikatSiswa s) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.primary, width: 3),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(34, 22, 34, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFFDFC178), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _pdfHeader(s),
              _pdfBody(s),
              _pdfMetrics(s),
              _pdfFooter(s),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pdfHeader(SertifikatSiswa s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'asset/logo/Logo_TP.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(
                      Symbols.check,
                      size: 26,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.penerbit.toUpperCase(),
                      style: AppFonts.nunito(
                        size: 17,
                        weight: FontWeight.w900,
                        color: AppColors.primary,
                        letterSpacing: 1.5,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PLATFORM PEMBELAJARAN BAHASA JAWA',
                      style: AppFonts.nunito(
                        size: 10.5,
                        weight: FontWeight.w700,
                        color: AppColors.onSurfaceVariant,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'NOMOR SERTIFIKAT',
                  style: AppFonts.nunito(
                    size: 10,
                    weight: FontWeight.w800,
                    color: AppColors.gray400,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.nomorSertifikat,
                  style: AppFonts.nunito(
                    size: 14.5,
                    weight: FontWeight.w900,
                    color: AppColors.onSurface,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(height: 1, color: Color(0xFFEDE9FE)),
      ],
    );
  }

  Widget _pdfBody(SertifikatSiswa s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'SERTIFIKAT PENYELESAIAN',
          textAlign: TextAlign.center,
          style: AppFonts.nunito(
            size: 14,
            weight: FontWeight.w900,
            color: AppColors.brand500,
            letterSpacing: 2.8,
          ),
        ),
        const SizedBox(height: 8),
        Container(width: 68, height: 2.5, color: const Color(0xFFD9B35F)),
        const SizedBox(height: 12),
        Text(
          'Dengan bangga diberikan kepada',
          textAlign: TextAlign.center,
          style: AppFonts.nunito(
            size: 13.5,
            weight: FontWeight.w700,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 6),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Color(0xFFDDD6FE), width: 1.8),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                s.namaSiswa,
                textAlign: TextAlign.center,
                style: AppFonts.nunito(
                  size: 30,
                  weight: FontWeight.w900,
                  color: AppColors.onSurface,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          'NIS ${(s.nis ?? '').isNotEmpty ? s.nis : '-'} • Kelas ${(s.kelas ?? '').isNotEmpty ? s.kelas : '-'}',
          textAlign: TextAlign.center,
          style: AppFonts.nunito(
            size: 13,
            weight: FontWeight.w700,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Atas keberhasilan menyelesaikan seluruh materi pembelajaran dan evaluasi kuis pada topik',
          textAlign: TextAlign.center,
          style: AppFonts.nunito(
            size: 13,
            weight: FontWeight.w600,
            color: AppColors.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'BAGIAN ${s.urutanTopik}',
          style: AppFonts.nunito(
            size: 11.5,
            weight: FontWeight.w900,
            color: AppColors.brand500,
            letterSpacing: 2.0,
          ),
        ),
        const SizedBox(height: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              s.namaTopik,
              textAlign: TextAlign.center,
              style: AppFonts.nunito(
                size: 23,
                weight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pdfMetrics(SertifikatSiswa s) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: Color(0xFFEDE9FE)),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _metric('${s.totalUnit} Unit', 'MATERI SELESAI'),
            const VerticalDivider(width: 1, color: Color(0xFFEDE9FE)),
            _metric('${s.totalSoal} Soal', 'KUIS LULUS'),
            const VerticalDivider(width: 1, color: Color(0xFFEDE9FE)),
            _metric(
              '${s.rataSkor} / 100',
              'RATA-RATA SKOR',
              valueColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _pdfFooter(SertifikatSiswa s) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DITERBITKAN PADA',
                    style: AppFonts.nunito(
                      size: 10,
                      weight: FontWeight.w800,
                      color: AppColors.gray400,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.tanggalTerbitFormatted,
                    style: AppFonts.nunito(
                      size: 14,
                      weight: FontWeight.w900,
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _SinauSeal(size: 76),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'DITERBITKAN OLEH',
                    style: AppFonts.nunito(
                      size: 10,
                      weight: FontWeight.w800,
                      color: AppColors.gray400,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Container(
                    width: 112,
                    height: 1,
                    color: const Color(0xFFDDD6FE),
                    margin: const EdgeInsets.symmetric(vertical: 5),
                  ),
                  Text(
                    s.penerbit.toUpperCase(),
                    style: AppFonts.nunito(
                      size: 14,
                      weight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    'Platform Pembelajaran Bahasa Jawa',
                    textAlign: TextAlign.right,
                    style: AppFonts.nunito(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => _copyText(s.kodeVerifikasi, 'Kode verifikasi'),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'Kode: ${s.kodeVerifikasi}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Symbols.content_copy,
                  size: 14,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _metric(String value, String label, {Color? valueColor}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              textAlign: TextAlign.center,
              style: AppFonts.nunito(
                size: 17,
                weight: FontWeight.w900,
                color: valueColor ?? AppColors.onSurface,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppFonts.nunito(
                size: 10.5,
                weight: FontWeight.w800,
                color: AppColors.gray400,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _savedActionsCard(SavedPdfResult saved, SertifikatSiswa s) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA7F3D0), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.check_circle, size: 18, color: Color(0xFF059669)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tersimpan di ${saved.locationLabel}',
                  style: AppFonts.nunito(
                    size: 12,
                    weight: FontWeight.w800,
                    color: const Color(0xFF065F46),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await SertifikatPdfExporter.open(saved);
                    if (!ok && mounted) {
                      _snack('Tidak ada aplikasi pembuka PDF di perangkat ini.');
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF047857),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF6EE7B7)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Symbols.open_in_new, size: 16),
                  label: Text(
                    'Buka PDF',
                    style: AppFonts.nunito(size: 12, weight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await SertifikatPdfExporter.share(
                      saved,
                      s.suggestedFilename,
                    );
                    if (!ok && mounted) {
                      _snack('Fitur bagikan tidak tersedia di platform ini.');
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF047857),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFF6EE7B7)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Symbols.share, size: 16),
                  label: Text(
                    'Bagikan',
                    style: AppFonts.nunito(size: 12, weight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SinauSeal extends StatelessWidget {
  const _SinauSeal({this.size = 66});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SinauSealPainter()),
    );
  }
}

class _SinauSealPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final rScale = size.width / 84.0;

    canvas.drawCircle(
      c,
      38 * rScale,
      Paint()..color = const Color(0xFFFFFDF8),
    );
    canvas.drawCircle(
      c,
      38 * rScale,
      Paint()
        ..color = const Color(0xFFDFC178)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * rScale,
    );

    // Lingkaran putus-putus ungu
    final dashPaint = Paint()
      ..color = AppColors.primary600
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * rScale;
    final dashRadius = 32 * rScale;
    const count = 24;
    for (var i = 0; i < count; i++) {
      final start = (2 * math.pi / count) * i;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: dashRadius),
        start,
        (math.pi / count) * 1.1,
        false,
        dashPaint,
      );
    }

    canvas.drawCircle(
      c,
      24 * rScale,
      Paint()..color = AppColors.primary,
    );

    // Bintang emas di tengah segel
    final star = Path();
    const points = 5;
    final outerR = 11.5 * rScale;
    final innerR = 5.0 * rScale;
    final starCenter = Offset(c.dx, c.dy - 4.5 * rScale);
    for (var i = 0; i < points * 2; i++) {
      final angle = -math.pi / 2 + (math.pi / points) * i;
      final rad = i.isEven ? outerR : innerR;
      final pt = Offset(
        starCenter.dx + math.cos(angle) * rad,
        starCenter.dy + math.sin(angle) * rad,
      );
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFDFC178));

    final tp = TextPainter(
      text: TextSpan(
        text: 'SINAU',
        style: TextStyle(
          color: Colors.white,
          fontSize: 7.2 * rScale,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.0 * rScale,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(c.dx - tp.width / 2, c.dy + 9.0 * rScale),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
