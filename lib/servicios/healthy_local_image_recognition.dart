import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

/// Clasificación REAL de la fotografía con ML Kit, ejecutada en Android.
/// No usa Firebase, no sube la imagen ni altera el progreso del usuario.
class HealthyLocalImageRecognition {
  const HealthyLocalImageRecognition();

  static bool _processing = false;

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<List<HealthyDetectedLabel>> analyze(Uint8List jpeg) async {
    if (!supported) {
      throw UnsupportedError(
        'El reconocimiento local requiere Android o iOS.');
    }
    if (jpeg.isEmpty || jpeg.lengthInBytes > 250 * 1024) {
      throw const FormatException(
        'Se necesita una fotografía JPEG de hasta 250 KB.');
    }
    if (_processing) {
      throw StateError('Ya hay una fotografía en análisis.');
    }
    _processing = true;
    Directory? directory;
    ImageLabeler? labeler;
    try {
      directory = await Directory.systemTemp.createTemp('healthy_vision_');
      final file = File('${directory.path}/fotografia.jpg');
      await file.writeAsBytes(jpeg, flush: true);
      labeler = ImageLabeler(
        options: ImageLabelerOptions(confidenceThreshold: 0.3));
      final labels = await labeler.processImage(
        InputImage.fromFilePath(file.path),
      );
      final ordered = labels.map((label) => HealthyDetectedLabel(
        label.label, label.confidence,
      )).toList()
        ..sort((a, b) => b.confidence.compareTo(a.confidence));
      return ordered.take(12).toList(growable: false);
    } finally {
      // Cerrar el motor incluso si el plugin responde con una excepción.
      try {
        await labeler?.close();
      } catch (_) {}
      try {
        if (directory != null && await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } catch (_) {}
      _processing = false;
    }
  }

}

class HealthyDetectedLabel {
  const HealthyDetectedLabel(this.name, this.confidence);

  final String name;
  final double confidence;
}
