import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'sertifikat_pdf_exporter.dart';

const MethodChannel _channel = MethodChannel('com.example.sjmobile/sertifikat_pdf');

String _safeFilename(String filename) {
  final clean = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
  return clean.toLowerCase().endsWith('.pdf') ? clean : '$clean.pdf';
}

Future<SavedPdfResult> savePdf(Uint8List bytes, String filename) async {
  final safeName = _safeFilename(filename);

  if (Platform.isAndroid || Platform.isIOS) {
    final res = await _channel.invokeMapMethod<String, dynamic>('savePdf', {
      'bytes': bytes,
      'filename': safeName,
    });
    final uri = (res?['uri'] ?? '').toString();
    final location = (res?['location'] ?? safeName).toString();
    return SavedPdfResult(locationLabel: location, uriOrPath: uri);
  }

  final dir = (await getDownloadsDirectory()) ??
      await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return SavedPdfResult(locationLabel: file.path, uriOrPath: file.path);
}

Future<bool> openPdf(SavedPdfResult saved) async {
  if (saved.uriOrPath.isEmpty) return false;

  if (Platform.isAndroid || Platform.isIOS) {
    final ok = await _channel.invokeMethod<bool>('openPdf', {
      'uri': saved.uriOrPath,
    });
    return ok ?? false;
  }

  try {
    if (Platform.isLinux) {
      await Process.run('xdg-open', [saved.uriOrPath]);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.run('open', [saved.uriOrPath]);
      return true;
    }
    if (Platform.isWindows) {
      await Process.run('cmd', ['/c', 'start', '', saved.uriOrPath]);
      return true;
    }
  } catch (_) {
    return false;
  }
  return false;
}

Future<bool> sharePdf(SavedPdfResult saved, String filename) async {
  if (saved.uriOrPath.isEmpty) return false;

  if (Platform.isAndroid || Platform.isIOS) {
    final ok = await _channel.invokeMethod<bool>('sharePdf', {
      'uri': saved.uriOrPath,
      'filename': _safeFilename(filename),
    });
    return ok ?? false;
  }

  return openPdf(saved);
}
