import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/location_helper.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Devuelve los minutos de tolerancia, o null si cancela
Future<int?> _askLateTolerance(BuildContext context) {
  var selectedMinutes = 10;

  return showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Iniciar toma de asistencia'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cuenta como "tarde" quien marque después de:'),
            DropdownButton<int>(
              isExpanded: true,
              value: selectedMinutes,
              items: const [
                DropdownMenuItem(value: 0, child: Text('Sin estado "tarde"')),
                DropdownMenuItem(value: 5, child: Text('5 minutos')),
                DropdownMenuItem(value: 10, child: Text('10 minutos')),
                DropdownMenuItem(value: 15, child: Text('15 minutos')),
                DropdownMenuItem(value: 20, child: Text('20 minutos')),
              ],
              onChanged: (value) {
                setDialogState(() => selectedMinutes = value ?? 10);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(selectedMinutes),
            child: const Text('Iniciar'),
          ),
        ],
      ),
    ),
  );
}

// openScanner = true abre la pantalla donde el docente escanea a los estudiantes
Future<void> startAttendanceSession(
  BuildContext context,
  WidgetRef ref,
  Course course, {
  bool openScanner = false,
}) async {
  final lateAfterMinutes = await _askLateTolerance(context);
  if (lateAfterMinutes == null || !context.mounted) return;

  context.showMessage('Obteniendo tu ubicación...');

  try {
    // La ubicación del docente es el punto de referencia del salón
    final position = await LocationHelper.getCurrentPosition();
    if (!context.mounted) return;

    final sessionId = await ref
        .read(sessionRepositoryProvider)
        .startSession(
          courseId: course.id,
          latitude: position.latitude,
          longitude: position.longitude,
          lateAfterMinutes: lateAfterMinutes,
        );
    if (!context.mounted) return;

    final screen = openScanner ? 'scan' : 'qr';
    context.push('/teacher/session/$sessionId/$screen');
  } catch (e) {
    if (context.mounted) {
      context.showMessage(AppException.messageOf(e), error: true);
    }
  }
}
