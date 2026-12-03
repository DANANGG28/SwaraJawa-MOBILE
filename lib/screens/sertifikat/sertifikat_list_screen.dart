import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_fonts.dart';
import '../../models/sertifikat.dart';
import '../../models/topik.dart';
import '../../state/app_state.dart';
import '../../widgets/sj_widgets.dart';
import '../profile/edit_profile_screen.dart';
import 'sertifikat_detail_screen.dart';

/// Daftar seluruh sertifikat topik milik siswa (terbit + siap diklaim).
class SertifikatListScreen extends StatefulWidget {
  const SertifikatListScreen({super.key, this.initialItems});

  final List<SertifikatSiswa>? initialItems;

  @override
  State<SertifikatListScreen> createState() => _SertifikatListScreenState();
}

class _SertifikatListScreenState extends State<SertifikatListScreen> {
  List<SertifikatSiswa> _earned = const [];
  List<Topik> _claimableTopiks = const [];
  List<Topik> _profileIncompleteTopiks = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null) {
      _earned = widget.initialItems!;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<AppState>();
      final results = await Future.wait<dynamic>([
        state.sertifikat.daftar(),
        state.materi.daftarTopik(),
      ]);

      final earned = results[0] as List<SertifikatSiswa>;
      final topiks = results[1] as List<Topik>;
      final issuedTopikIds = earned.map((e) => e.topikId).toSet();

      final claimable = topiks
          .where((t) =>
              t.sertifikat.unlocked && !issuedTopikIds.contains(t.id))
          .toList();
      final incomplete = topiks
          .where((t) => t.sertifikat.profileIncomplete)
          .toList();

      if (!mounted) return;
      setState(() {
        _earned = earned;
        _claimableTopiks = claimable;
        _profileIncompleteTopiks = incomplete;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openDetail({
    required String topikId,
    String? nama,
    int? urutan,
    SertifikatSiswa? initial,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SertifikatDetailScreen(
          topikId: topikId,
          topikNama: nama,
          topikUrutan: urutan,
          initialSertifikat: initial,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _openEditProfile() async {
    final appState = context.read<AppState>();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    await appState.refreshSiswa();
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Symbols.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Sertifikat Saya',
          style: AppFonts.epilogue(
            size: 16,
            weight: FontWeight.w800,
            color: AppColors.onSurface,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppColors.primary600,
          onRefresh: _load,
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _earned.isEmpty && _claimableTopiks.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary600),
      );
    }

    if (_error != null && _earned.isEmpty && _claimableTopiks.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 60),
          SjCard(
            child: Column(
              children: [
                const Icon(Symbols.cloud_off, size: 42, color: AppColors.gray400),
                const SizedBox(height: 10),
                Text(
                  'Gagal memuat sertifikat',
                  style: AppFonts.nunito(size: 16, weight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppFonts.nunito(
                    size: 13,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SjButton(
                  label: 'Coba Lagi',
                  icon: Symbols.refresh,
                  onPressed: _load,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final emptyAll = _earned.isEmpty &&
        _claimableTopiks.isEmpty &&
        _profileIncompleteTopiks.isEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      children: [
        _summaryBanner(),
        if (_profileIncompleteTopiks.isNotEmpty) ...[
          const SizedBox(height: 14),
          _incompleteBanner(_profileIncompleteTopiks),
        ],
        if (_claimableTopiks.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionTitle('Sertifikat Siap Diterbitkan (${_claimableTopiks.length})'),
          const SizedBox(height: 10),
          for (final t in _claimableTopiks) ...[
            _claimableCard(t),
            const SizedBox(height: 12),
          ],
        ],
        if (_earned.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionTitle('Sertifikat Terbit (${_earned.length})'),
          const SizedBox(height: 10),
          for (final item in _earned) ...[
            _earnedCard(item),
            const SizedBox(height: 12),
          ],
        ],
        if (emptyAll) ...[
          const SizedBox(height: 16),
          _emptyStateCard(),
        ],
      ],
    );
  }

  Widget _summaryBanner() {
    final totalReady = _earned.length + _claimableTopiks.length;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary700, AppColors.primary600],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.brand700, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Symbols.workspace_premium,
              size: 28,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalReady Sertifikat Tersedia',
                  style: AppFonts.epilogue(
                    size: 16,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Selesaikan seluruh soal pada satu topik (skor minimal 70) untuk meraih sertifikat resmi PDF.',
                  style: AppFonts.manrope(
                    size: 12,
                    weight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _incompleteBanner(List<Topik> list) {
    final names = list.map((e) => e.nama).join(', ');
    return SjCard(
      padding: const EdgeInsets.all(16),
      radius: 20,
      color: const Color(0xFFFFFBEB),
      borderColor: const Color(0xFFFCD34D),
      shadow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Symbols.person_add, size: 22, color: Color(0xFFB45309)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lengkapi NIS & Kelas untuk membuka sertifikat topik: $names',
                  style: AppFonts.nunito(
                    size: 13,
                    weight: FontWeight.w800,
                    color: const Color(0xFF78350F),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SjButton(
            label: 'Lengkapi NIS & Kelas',
            icon: Symbols.edit_square,
            backgroundColor: const Color(0xFFD97706),
            onPressed: _openEditProfile,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: AppFonts.epilogue(
        size: 13,
        weight: FontWeight.w800,
        color: AppColors.onSurface,
      ),
    );
  }

  Widget _claimableCard(Topik topik) {
    return SjCard(
      padding: const EdgeInsets.all(18),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'SIAP DITERBITKAN',
                  style: AppFonts.nunito(
                    size: 10,
                    weight: FontWeight.w900,
                    color: const Color(0xFF047857),
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'Skor rata-rata ${topik.rataSkor}/100',
                style: AppFonts.nunito(
                  size: 12,
                  weight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Bagian ${topik.urutan} — ${topik.nama}',
            style: AppFonts.nunito(
              size: 16,
              weight: FontWeight.w900,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${topik.totalUnit} Unit • ${topik.lulusCount}/${topik.totalSoal} soal lulus',
            style: AppFonts.nunito(
              size: 12,
              weight: FontWeight.w700,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SjButton(
            label: 'Lihat & Download Sertifikat',
            icon: Symbols.workspace_premium,
            backgroundColor: AppColors.green500,
            onPressed: () => _openDetail(
              topikId: topik.id,
              nama: topik.nama,
              urutan: topik.urutan,
            ),
          ),
        ],
      ),
    );
  }

  Widget _earnedCard(SertifikatSiswa item) {
    return SjCard(
      padding: const EdgeInsets.all(18),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'BAGIAN ${item.urutanTopik}',
                style: AppFonts.nunito(
                  size: 11,
                  weight: FontWeight.w900,
                  color: AppColors.brand600,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'TERBIT',
                  style: AppFonts.nunito(
                    size: 10,
                    weight: FontWeight.w900,
                    color: const Color(0xFF047857),
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.namaTopik,
            style: AppFonts.nunito(
              size: 17,
              weight: FontWeight.w900,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'No: ${item.nomorSertifikat}',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _statChip(Symbols.grade, 'Skor ${item.rataSkor}/100'),
              _statChip(Symbols.layers, '${item.totalUnit} Unit'),
              _statChip(Symbols.quiz, '${item.totalSoal} Soal'),
              _statChip(Symbols.calendar_today, item.tanggalTerbitFormatted),
            ],
          ),
          const SizedBox(height: 14),
          SjButton(
            label: 'Lihat & Download PDF',
            icon: Symbols.workspace_premium,
            backgroundColor: AppColors.green500,
            onPressed: () => _openDetail(
              topikId: item.topikId,
              nama: item.namaTopik,
              urutan: item.urutanTopik,
              initial: item,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary600),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppFonts.nunito(
              size: 11,
              weight: FontWeight.w800,
              color: AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyStateCard() {
    return SjCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.primaryFixed,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Symbols.workspace_premium,
              size: 34,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum ada sertifikat',
            style: AppFonts.nunito(
              size: 17,
              weight: FontWeight.w900,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Selesaikan seluruh soal pada satu topik dengan skor minimal 70 dan lengkapi NIS & Kelas untuk membuka sertifikat.',
            textAlign: TextAlign.center,
            style: AppFonts.nunito(
              size: 13,
              weight: FontWeight.w600,
              color: AppColors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
