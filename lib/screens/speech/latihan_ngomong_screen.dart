import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';

import '../../core/audio/tts_playback.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_fonts.dart';
import '../../state/app_state.dart';
import '../../widgets/preppy_pill_avatar.dart';

class ChatTurn {
  final bool isUser;
  final String text;
  final String? audioBase64;
  final String? audioUrl;

  ChatTurn({
    required this.isUser,
    required this.text,
    this.audioBase64,
    this.audioUrl,
  });
}

/// Pertanyaan penutup yang wajib mengakhiri setiap ucapan Si Swara.
const String _closingQuestion = 'Apa lagi yang mau kamu tanyakan?';

class LatihanNgomongScreen extends StatefulWidget {
  const LatihanNgomongScreen({super.key});

  @override
  State<LatihanNgomongScreen> createState() => _LatihanNgomongScreenState();
}

class _LatihanNgomongScreenState extends State<LatihanNgomongScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  // Riwayat percakapan
  final List<ChatTurn> _history = [];

  // Status perekaman & AI
  bool _recording = false;
  bool _processing = false;
  bool _aiSpeaking = false;
  bool _isHolding = false;
  DateTime? _pressStartTime;
  double _audioLevel = 0.0;
  StreamSubscription<Amplitude>? _amplitudeSub;

  // Subtitle AI saat ini (seperti wadah subtitle di web)
  String? _currentAiSubtitle;
  Map<String, String?> _lastSpokenAudio = {'base64': null, 'url': null};

  // Mood & tatapan maskot Si Swara
  PillMood _mascotMood = PillMood.happy;
  Offset? _touchOffset;

  @override
  void initState() {
    super.initState();
    _initAudioPlayer();
    _loadInitialGreeting();
  }

  void _initAudioPlayer() {
    _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _aiSpeaking = false;
        _audioLevel = 0.0;
        _mascotMood = PillMood.happy;
      });
    });
  }

  void _loadInitialGreeting() {
    const greetingText =
        'Selamat datang! Saya Si Swara, teman belajar Anda. Silakan berbicara Bahasa Jawa atau tanya apa saja! $_closingQuestion';

    _history.add(ChatTurn(isUser: false, text: greetingText));

    _currentAiSubtitle = greetingText;
  }

  @override
  void dispose() {
    _amplitudeSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  RecordConfig _recordConfig() => kIsWeb
      ? const RecordConfig(encoder: AudioEncoder.opus)
      : const RecordConfig(encoder: AudioEncoder.aacLc);

  // 1. Interaksi Pencet & Tahan Animasi untuk Merekam
  Future<void> _handlePointerDown() async {
    if (_processing) return;

    // Jika AI sedang berbicara, potong audio agar user bisa langsung berbicara
    if (_aiSpeaking) {
      await _player.stop();
      if (!mounted) return;
      setState(() {
        _aiSpeaking = false;
      });
    }

    _isHolding = true;
    _pressStartTime = DateTime.now();
    HapticFeedback.heavyImpact();

    // Sesuai versi website: saat tombol mic/animasi ditekan, subtitle sebelumnya langsung menghilang
    setState(() {
      _currentAiSubtitle = null;
    });

    await _startRecording();
  }

  Future<void> _handlePointerUp() async {
    if (!_isHolding) return;
    _isHolding = false;

    final pressDuration = _pressStartTime != null
        ? DateTime.now().difference(_pressStartTime!)
        : Duration.zero;

    // Jika durasi terlalu singkat (< 400ms), batalkan dan beri tahu user untuk menahan
    if (pressDuration.inMilliseconds < 400) {
      await _abortRecording(showHint: true);
    } else {
      await _stopRecordingAndSend();
    }
  }

  Future<void> _handlePointerCancel() async {
    if (!_isHolding) return;
    _isHolding = false;
    await _abortRecording(showHint: false);
  }

  Future<void> _abortRecording({bool showHint = false}) async {
    _amplitudeSub?.cancel();
    if (_recording) {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _recording = false;
      _audioLevel = 0.0;
      _mascotMood = PillMood.happy;
    });
    if (showHint) {
      _snack('Tekan dan tahan Si Swara saat berbicara.');
    }
  }

  Future<void> _startRecording() async {
    if (_processing || _recording) return;

    try {
      if (!await _recorder.hasPermission()) {
        _snack('Izin mikrofon diperlukan untuk berbicara.');
        _isHolding = false;
        return;
      }

      await _player.stop();

      final path = kIsWeb
          ? 'tutor_${DateTime.now().millisecondsSinceEpoch}.webm'
          : '${(await getTemporaryDirectory()).path}/tutor_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(_recordConfig(), path: path);

      // Pastikan user belum melepas pointer sebelum recorder mulai
      if (!_isHolding) {
        try {
          await _recorder.stop();
        } catch (_) {}
        return;
      }

      if (!mounted) return;
      setState(() {
        _recording = true;
        _mascotMood = PillMood.neutral;
      });

      _amplitudeSub?.cancel();
      _amplitudeSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((amp) {
        if (!mounted) return;
        final currentDb = amp.current;
        final normalized = ((currentDb + 45.0) / 45.0).clamp(0.0, 1.0);

        setState(() => _audioLevel = normalized);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _recording = false;
          _isHolding = false;
        });
        _snack('Gagal miwiti mikrofon.');
      }
    }
  }

  Future<void> _stopRecordingAndSend() async {
    if (!_recording) return;

    _amplitudeSub?.cancel();
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _recording = false;
      _processing = true;
      _audioLevel = 0.0;
      _mascotMood = PillMood.thinking;
    });

    HapticFeedback.lightImpact();

    if (path != null) {
      await _kirimAudio(path);
    } else {
      setState(() {
        _processing = false;
        _mascotMood = PillMood.happy;
      });
    }
  }

  Future<void> _kirimAudio(String path) async {
    try {
      final speechService = context.read<AppState>().speech;

      final recent = _history.length > 4 ? _history.sublist(_history.length - 4) : _history;
      final historyPayload = recent.map((h) => {
        'role': h.isUser ? 'user' : 'assistant',
        'content': h.text,
      }).toList();

      final res = await speechService.interactVoiceTutor(
        audioPath: path,
        history: historyPayload,
        contextMode: 'free_talk',
      );

      if (!mounted) return;

      setState(() {
        if (res.transkripsiSiswa.isNotEmpty) {
          _history.add(ChatTurn(isUser: true, text: res.transkripsiSiswa));
        }

        _history.add(ChatTurn(
          isUser: false,
          text: res.balasanTeks,
          audioBase64: res.audioBase64,
          audioUrl: res.audioUrl,
        ));

        _currentAiSubtitle = res.balasanTeks;
        _lastSpokenAudio = {
          'base64': res.audioBase64,
          'url': res.audioUrl,
        };

        _processing = false;
        _mascotMood = _mapMood(res.expression);
        _aiSpeaking = true;
      });

      // Putar audio langsung dari memory base64 / URL
      await TtsPlayback.playBase64OrUrl(
        _player,
        audioBase64: res.audioBase64,
        audioUrl: res.audioUrl,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _mascotMood = PillMood.happy;
      });
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _mascotMood = PillMood.happy;
      });
      _snack('Gagal ngirim audio percakapan.');
    }
  }

  Future<void> _replayCurrentSubtitleAudio() async {
    final base64 = _lastSpokenAudio['base64'];
    final url = _lastSpokenAudio['url'];
    if (base64 == null && url == null) {
      if (_currentAiSubtitle != null) {
        await _speakText(_currentAiSubtitle!);
      }
      return;
    }

    setState(() {
      _aiSpeaking = true;
      _mascotMood = PillMood.speaking;
    });

    await TtsPlayback.playBase64OrUrl(
      _player,
      audioBase64: base64,
      audioUrl: url,
    );
  }

  Future<void> _speakText(String text) async {
    try {
      final res = await context.read<AppState>().speech.tts(text);
      setState(() {
        _aiSpeaking = true;
        _mascotMood = PillMood.speaking;
      });
      await TtsPlayback.playTts(_player, res);
    } catch (_) {
      _snack('Gagal muter swanten lafal.');
    }
  }

  PillMood _mapMood(String expression) {
    switch (expression.toLowerCase()) {
      case 'happy':
        return PillMood.happy;
      case 'excited':
        return PillMood.excited;
      case 'thinking':
        return PillMood.thinking;
      case 'sad':
        return PillMood.sad;
      case 'curious':
        return PillMood.curious;
      default:
        return PillMood.speaking;
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  void _updateTouch(Offset globalPos) {
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box != null) {
      final local = box.globalToLocal(globalPos);
      final center = Offset(box.size.width / 2, 220);
      setState(() {
        _touchOffset = local - center;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBg,
      body: SafeArea(
        child: Listener(
          onPointerDown: (e) => _updateTouch(e.position),
          onPointerMove: (e) => _updateTouch(e.position),
          onPointerUp: (_) => setState(() => _touchOffset = null),
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: _buildStageContainer(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Panggung Utama AI Voice Tutor (Single Unified Container persis versi Website)
  Widget _buildStageContainer() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gray200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. Center Mascot Stage: PreppyPillAvatar Interaktif (Tombol Mic Utama)
          _buildMascotInteractiveStage(),

          const SizedBox(height: 16),

          // 2. Wadah Subtitle AI (Muncul saat/setelah AI berbicara)
          if (_currentAiSubtitle != null && _currentAiSubtitle!.isNotEmpty) ...[
            _buildAiSubtitleCard(),
          ],
        ],
      ),
    );
  }

  // Maskot Kapsul Oval Interaktif: User pencet & tahan animasi untuk merekam, lepas auto-selesai
  Widget _buildMascotInteractiveStage() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Listener(
          onPointerDown: (_) => _handlePointerDown(),
          onPointerUp: (_) => _handlePointerUp(),
          onPointerCancel: (_) => _handlePointerCancel(),
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: _recording ? 1.05 : 1.0,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            child: PreppyPillAvatar(
              mood: _mascotMood,
              size: 135,
              isSpeaking: _aiSpeaking,
              isRecording: _recording,
              audioLevel: _audioLevel,
              touchOffset: _touchOffset,
              showAudioPulse: _recording || _aiSpeaking,
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Badge Petunjuk Mic (Interaktif sesuai state)
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _recording
                ? const Color(0xFFFEF2F2)
                : AppColors.primaryFixed,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: _recording
                  ? const Color(0xFFFECACA)
                  : AppColors.primaryFixedDim,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_processing)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary700,
                  ),
                )
              else
                Icon(
                  _recording
                      ? Symbols.radio_button_checked_rounded
                      : (_aiSpeaking
                          ? Symbols.volume_up_rounded
                          : Symbols.mic_rounded),
                  size: 17,
                  color: _recording
                      ? const Color(0xFFDC2626)
                      : AppColors.primary700,
                ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _recording
                      ? 'Mendengarkan... (Lepas untuk mengirim)'
                      : (_processing
                          ? 'Si Swara sedang memikirkan jawaban...'
                          : (_aiSpeaking
                              ? 'Si Swara sedang bicara...'
                              : 'Tekan & tahan Si Swara untuk berbicara')),
                  style: AppFonts.epilogue(
                    size: 12.5,
                    weight: FontWeight.w700,
                    color: _recording
                        ? const Color(0xFFDC2626)
                        : AppColors.primary700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Wadah Subtitle AI (Hanya Muncul Saat/Setelah AI Berbicara)
  Widget _buildAiSubtitleCard() {
    final text = _currentAiSubtitle;
    if (text == null || text.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primaryFixedDim.withValues(alpha: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(top: 2),
            decoration: const BoxDecoration(
              color: AppColors.primary600,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              'S',
              style: AppFonts.epilogue(
                size: 12.5,
                weight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppFonts.manrope(
                size: 13.5,
                weight: FontWeight.w500,
                color: AppColors.onSurface,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _replayCurrentSubtitleAudio,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.primaryFixedDim),
              ),
              child: const Icon(
                Symbols.volume_up_rounded,
                size: 18,
                color: AppColors.primary700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
