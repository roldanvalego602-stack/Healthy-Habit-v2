import 'dart:io';
import 'dart:typed_data';

/// Archivo efímero y aislado para ML Kit en Android/iOS.
/// No se guarda en la galería ni se transmite a ningún servidor.
Future<String> writeHealthyVisionTemporaryJpeg(Uint8List jpeg) async {
  final directory = await Directory.systemTemp.createTemp('healthy_vision_');
  try {
    final file = File('${directory.path}${Platform.pathSeparator}foto.jpg');
    await file.writeAsBytes(jpeg, flush: true);
    return file.path;
  } catch (_) {
    try {
      await directory.delete(recursive: true);
    } catch (_) {}
    rethrow;
  }
}

/// Solo se borra el directorio efímero creado por el servicio.
/// Un path externo nunca debe autorizar borrados arbitrarios.
Future<void> deleteHealthyVisionTemporaryJpeg(String path) async {
  final parent = File(path).parent;
  final name = parent.path.split(Platform.pathSeparator).last;
  if (!name.startsWith('healthy_vision_')) return;
  try {
    if (await parent.exists()) await parent.delete(recursive: true);
  } catch (_) {
    // La limpieza no debe ocultar el resultado del etiquetado.
  }
}
