import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/roster_entry.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Menú para marcar o corregir a mano el estado de un estudiante.
// Lo usan la pantalla del QR y la del escáner de carnés.
class AttendanceStatusSheet {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    required String sessionId,
    required RosterEntry entry,
  }) async {
    final chosenStatus = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                entry.studentName.isEmpty
                    ? entry.studentCode
                    : entry.studentName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.check_circle_outline,
                color: AppColors.primary,
              ),
              title: const Text('Presente'),
              onTap: () => Navigator.of(sheetContext).pop('present'),
            ),
            ListTile(
              leading: const Icon(Icons.access_time, color: AppColors.warning),
              title: const Text('Tarde'),
              onTap: () => Navigator.of(sheetContext).pop('late'),
            ),
            ListTile(
              leading: const Icon(
                Icons.cancel_outlined,
                color: AppColors.danger,
              ),
              title: const Text('Ausente'),
              onTap: () => Navigator.of(sheetContext).pop('absent'),
            ),
          ],
        ),
      ),
    );

    if (chosenStatus == null || !context.mounted) return;

    try {
      await ref
          .read(sessionRepositoryProvider)
          .setAttendanceManually(
            sessionId: sessionId,
            studentCode: entry.studentCode,
            status: chosenStatus,
          );
      ref.invalidate(sessionRosterProvider(sessionId));
      if (context.mounted) context.showMessage('Asistencia actualizada');
    } catch (e) {
      if (context.mounted) {
        context.showMessage(AppException.messageOf(e), error: true);
      }
    }
  }
}