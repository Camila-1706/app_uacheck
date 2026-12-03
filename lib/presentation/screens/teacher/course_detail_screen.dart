import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/quick_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/start_session_dialog.dart';

class CourseDetailScreen extends ConsumerWidget {
  final String courseId;

  const CourseDetailScreen({super.key, required this.courseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(teacherCoursesProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Detalle materia',
        showBackButton: true,
      ),
      body: SafeArea(
        child: coursesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppException.messageOf(error)),
                TextButton(
                  onPressed: () => ref.invalidate(teacherCoursesProvider),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
          data: (courses) {
            // Busco la materia que corresponde al id de la ruta
            final matches = courses.where((course) => course.id == courseId);
            if (matches.isEmpty) {
              return const Center(child: Text('No se encontró la materia.'));
            }
            return _buildContent(context, ref, matches.first);
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Course course,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar materia'),
        content: Text(
          'Se borrará "${course.title}" con sus estudiantes, sesiones y asistencias. '
          'Esto no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(courseRepositoryProvider).deleteCourse(course.id);
      ref.invalidate(teacherCoursesProvider);
      if (!context.mounted) return;
      context.showMessage('Materia eliminada');
      context.go('/teacher/courses');
    } catch (e) {
      if (context.mounted) {
        context.showMessage(AppException.messageOf(e), error: true);
      }
    }
  }

  Widget _buildLastSessionCard(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(courseStatsProvider(courseId));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: AppColors.border),
      ),
      child: statsAsync.when(
        loading: () => const Center(
          child: SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        error: (error, _) => Text(
          AppException.messageOf(error),
          style: const TextStyle(color: AppColors.danger, fontSize: 12),
        ),
        data: (stats) {
          if (!stats.hasSessions) {
            return const Text(
              'Aún no hay sesiones finalizadas en esta materia.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            );
          }

          // Las sesiones vienen de la más antigua a la más reciente
          final lastSession = stats.sessions.last;
          final sessionDate =
              '${lastSession.date.day} ${DateHelper.shortMonth(lastSession.date)}';

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ÚLTIMA SESIÓN · $sessionDate',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 10.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${lastSession.attendedCount} de ${stats.enrolledStudents} presentes',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 15.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Text(
                '${stats.sessionPercentage(lastSession)}%',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 22.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, Course course) {
    final headerLabel = course.code.isEmpty
        ? course.groupName
        : '${course.code} · ${course.groupName}';

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headerLabel,
                          style: TextStyle(
                            color: AppColors.primarySoft,
                            fontSize: 11.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          course.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${course.scheduleText} · ${course.classroom} · '
                          '${course.studentsCount} inscritos',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.co_present, color: Colors.white70, size: 28),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Text(
              'Accesos rápidos',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16.0,
              ),
            ),

            const SizedBox(height: 12),

            QuickActionTile(
              title: 'Generar código QR',
              icon: Icons.qr_code_2,
              onTap: () => startAttendanceSession(context, ref, course),
            ),

            QuickActionTile(
              title: 'Cargar listado (CSV)',
              subtitle: 'Importa o actualiza estudiantes',
              icon: Icons.file_upload_outlined,
              onTap: () => context.push('/teacher/course/$courseId/students'),
            ),

            QuickActionTile(
              title: 'Tomar asistencia',
              subtitle: 'Escanea el QR de tus estudiantes',
              icon: Icons.crop_free,
              onTap: () => startAttendanceSession(
                context,
                ref,
                course,
                openScanner: true,
              ),
            ),

            QuickActionTile(
              title: 'Estadísticas',
              subtitle: 'Consulta rendimiento y tendencias',
              icon: Icons.show_chart,
              onTap: () => context.push('/teacher/stats?courseId=$courseId'),
            ),

            QuickActionTile(
              title: 'Editar materia',
              subtitle: 'Nombre, grupo, aula u horario',
              icon: Icons.edit_outlined,
              onTap: () =>
                  context.push('/teacher/course/$courseId/edit', extra: course),
            ),

            QuickActionTile(
              title: 'Eliminar materia',
              subtitle: 'Borra la materia y su historial',
              icon: Icons.delete_outline,
              onTap: () => _confirmDelete(context, ref, course),
            ),

            const SizedBox(height: 12),
            _buildLastSessionCard(context, ref),
          ],
        ),
      ),
    );
  }
}
