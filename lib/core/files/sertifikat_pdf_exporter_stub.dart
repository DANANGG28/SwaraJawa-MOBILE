import 'dart:typed_data';

import 'sertifikat_pdf_exporter.dart';

Future<SavedPdfResult> savePdf(Uint8List bytes, String filename) {
  throw UnsupportedError('Platform tidak mendukung penyimpanan PDF.');
}

Future<bool> openPdf(SavedPdfResult saved) async => false;

Future<bool> sharePdf(SavedPdfResult saved, String filename) async => false;
