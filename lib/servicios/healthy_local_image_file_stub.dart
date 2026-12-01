import 'dart:typed_data';

/// Adaptador web: nunca se escribe una foto en un sistema de archivos local
/// ni se inicia ML Kit. El modo compañero permanece totalmente independiente.
Future<String> writeHealthyVisionTemporaryJpeg(Uint8List jpeg) async {
  throw UnsupportedError(
    'La visión local por ML Kit solo está disponible en Android o iOS.');
}

Future<void> deleteHealthyVisionTemporaryJpeg(String path) async {}
