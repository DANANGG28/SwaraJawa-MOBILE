import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sjmobile/core/theme/app_theme.dart';
import 'package:sjmobile/screens/speech/latihan_ngomong_screen.dart';
import 'package:sjmobile/state/app_state.dart';
import 'package:sjmobile/widgets/preppy_pill_avatar.dart';

void main() {
  testWidgets('LatihanNgomongScreen hanya menampilkan maskot dan subtitle AI', (tester) async {
    final appState = AppState();

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LatihanNgomongScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 1. Maskot animasi PreppyPillAvatar tetap jadi fokus panggung
    expect(find.byType(PreppyPillAvatar), findsOneWidget);

    // 2. Badge petunjuk mic interaktif
    expect(find.text('Tekan & tahan Si Swara untuk berbicara'), findsOneWidget);

    // 3. Subtitle AI awal ditutup pertanyaan lanjutan
    expect(find.textContaining('Selamat datang! Saya Si Swara'), findsOneWidget);
    expect(find.textContaining('Apa lagi yang mau kamu tanyakan?'), findsOneWidget);

    // 4. Header panggung, kartu tirukan, footer, dan form ketik sudah dihapus
    expect(find.text('Si Swara'), findsNothing);
    expect(find.text('Aktif · Tutor Bicara Bahasa Jawa'), findsNothing);
    expect(find.text('1.0x'), findsNothing);
    expect(find.text('Kosakata'), findsNothing);
    expect(find.text('Coba tirukan kalimat Jawa ini:'), findsNothing);
    expect(find.text('Mode Hands-Free'), findsNothing);
    expect(find.text('Ketik Pertanyaan'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });
}
