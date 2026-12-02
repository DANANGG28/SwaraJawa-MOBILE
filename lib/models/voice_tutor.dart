/// Hasil respon interaktif Voice Tutor dari backend (POST /api/voice-tutor/interact).
class VoiceTutorResult {
  final bool mock;
  final String transkripsiSiswa;
  final String balasanTeks;
  final String expression;
  final String? audioBase64;
  final String? audioUrl;

  const VoiceTutorResult({
    this.mock = false,
    required this.transkripsiSiswa,
    required this.balasanTeks,
    this.expression = 'happy',
    this.audioBase64,
    this.audioUrl,
  });

  factory VoiceTutorResult.fromJson(Map<String, dynamic> json) {
    return VoiceTutorResult(
      mock: json['mock'] == true,
      transkripsiSiswa: (json['transkripsi_siswa'] ?? json['transkripsi'] ?? '').toString(),
      balasanTeks: (json['balasan_teks'] ?? json['feedback_text'] ?? '').toString(),
      expression: (json['expression'] ?? 'happy').toString(),
      audioBase64: json['audio_base64']?.toString(),
      audioUrl: json['audio_url']?.toString(),
    );
  }
}
