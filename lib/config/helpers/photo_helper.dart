import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'app_exception.dart';

class PhotoHelper {
  // Devuelve los bytes de la foto elegida, o null si la persona cancela
  static Future<Uint8List?> pickPhoto(ImageSource source) async {
    try {
      final pickedFile = await ImagePicker().pickImage(
        source: source,
        maxWidth: 512,
        imageQuality: 70,
      );
      if (pickedFile == null) return null;
      return await pickedFile.readAsBytes();
    } catch (_) {
      throw const AppException(
        'No se pudo abrir la cámara o la galería. Revisa los permisos.',
      );
    }
  }
}
