import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:image_picker/image_picker.dart';

import '../../../config/helpers/app_exception.dart';
import '../../../config/helpers/cache_helper.dart';
import '../../../config/helpers/context_extensions.dart';
import '../../../config/helpers/photo_helper.dart';

class ProfileDialogs {
  static Future<void> showClearCacheDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar caché'),
        content: const Text(
          'Se borrarán los archivos temporales, como los reportes que ya '
          'exportaste. Tus datos de asistencia no se tocan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await CacheHelper.clearCache();
    ref.invalidate(cacheSizeProvider); // vuelve a calcular el tamaño

    if (context.mounted) context.showMessage('Caché eliminada');
  }

  static Future<void> showChangePhotoSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final imageBytes = await PhotoHelper.pickPhoto(source);
      if (imageBytes == null) return; // canceló

      if (context.mounted) context.showMessage('Subiendo foto...');
      await ref.read(authProvider.notifier).updatePhoto(imageBytes);
      if (context.mounted) context.showMessage('Foto actualizada');
    } catch (e) {
      if (context.mounted) {
        context.showMessage(AppException.messageOf(e), error: true);
      }
    }
  }

  static void showHelpSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Centro de soporte UACheck',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: Icon(Icons.email_outlined, color: AppColors.primary),
              title: const Text('Correo de soporte'),
              subtitle: const Text('uacheck1@gmail.com'),
            ),
            ListTile(
              leading: Icon(Icons.qr_code_scanner, color: AppColors.primary),
              title: const Text('¿Problemas con el QR o GPS?'),
              subtitle: const Text(
                'Verifica que tengas el GPS activo o muestra tu carné digital.',
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  static void showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Estás seguro de que deseas salir de tu cuenta?'),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              final container = ProviderScope.containerOf(context);
              context.pop();
              container.read(authProvider.notifier).logout();
            },
            child: const Text('Salir'),
          ),
        ],
      ),
    );
  }
}
