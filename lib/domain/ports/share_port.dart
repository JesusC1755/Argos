import '../models/share_target.dart';

abstract class IShare {
  /// Las apps que aceptan un enlace, en el orden del sistema.
  Future<List<ShareTarget>> targets();

  /// Envía [text] directamente a [target]. [subject] es el asunto para las apps que lo usan (correo).
  Future<void> shareTo(ShareTarget target, String text, {String? subject});

  /// Abre el selector del sistema con [text], con todas las opciones.
  Future<void> shareText(String text, {String? subject});
}
