import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'sertifikat_pdf_exporter.dart';

String _safeFilename(String filename) {
  final clean = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
  return clean.toLowerCase().endsWith('.pdf') ? clean : '$clean.pdf';
}

Future<SavedPdfResult> savePdf(Uint8List bytes, String filename) async {
  final safeName = _safeFilename(filename);
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = safeName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);

  return SavedPdfResult(
    locationLabel: safeName,
    uriOrPath: safeName,
    openedInBrowser: true,
  );
}

Future<bool> openPdf(SavedPdfResult saved) async => saved.openedInBrowser;

Future<bool> sharePdf(SavedPdfResult saved, String filename) async => false;
