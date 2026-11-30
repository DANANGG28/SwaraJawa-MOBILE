import 'dart:typed_data';

import 'sertifikat_pdf_exporter_stub.dart'
    if (dart.library.io) 'sertifikat_pdf_exporter_io.dart'
    if (dart.library.js_interop) 'sertifikat_pdf_exporter_web.dart' as impl;

class SavedPdfResult {
  const SavedPdfResult({
    required this.locationLabel,
    required this.uriOrPath,
    this.openedInBrowser = false,
  });

  final String locationLabel;
  final String uriOrPath;
  final bool openedInBrowser;
}

/// Menyimpan, membuka, dan membagikan file PDF sertifikat lintas platform.
class SertifikatPdfExporter {
  const SertifikatPdfExporter._();

  static Future<SavedPdfResult> save(Uint8List bytes, String filename) =>
      impl.savePdf(bytes, filename);

  static Future<bool> open(SavedPdfResult saved) => impl.openPdf(saved);

  static Future<bool> share(SavedPdfResult saved, String filename) =>
      impl.sharePdf(saved, filename);
}
