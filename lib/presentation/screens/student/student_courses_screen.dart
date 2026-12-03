import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class StudentCoursesScreen extends ConsumerWidget {
  const StudentCoursesScreen({super.key});

  static const _dayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  static const _monthNames = [
    'Ene',
    'Feb',
    'Mar',
    'Abr',
    'May',
    'Jun',
    'Jul',
    'Ago',
    'Sep',
    'Oct',
    'Nov',
    'Dic',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coursesAsync = ref.watch(studentCoursesProvider);

    return Scaffold(
      appBar: const CustomAppBar(title: 'Clases'),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: coursesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => _buildError(ref, error),
              data: (courses) => _buildContent(context, courses),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(indexActual: 1),
    );
  }

  Widget _buildError(WidgetRef ref, Object error) {
    return Column(
      children: [
        Text(
          AppException.messageOf(error),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.danger),
        ),
        TextButton(
          onPressed: () => ref.invalidate(studentCoursesProvider),
          child: const Text('Reintentar'),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, List<Course> courses) {
    final now = DateTime.now();
    final todayText =
        '${_dayNames[now.weekday - 1]}, ${now.day} ${_monthNames[now.month - 1]}';

    final todayCourses = Course.forToday(courses, now);
    final featuredCourse = _pickFeaturedCourse(todayCourses, now);
    final otherTodayCourses = todayCourses
        .where((course) => course.id != featuredCourse?.id)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Tus Materias de Hoy',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Text(
              todayText,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (courses.isEmpty)
          _buildMessage(
            'Aún no estás matriculado en ninguna materia. '
            'Aparecerán aquí cuando tu docente cargue el listado.',
          )
        else if (featuredCourse == null)
          _buildMessage(
            todayCourses.isEmpty
                ? 'Hoy no tienes clases.'
                : 'Ya terminaron tus clases de hoy.',
          )
        else
          _buildFeaturedCard(context, featuredCourse),

        if (otherTodayCourses.isNotEmpty) ...[
          const SizedBox(height: 20),
          for (final course in otherTodayCourses)
            _buildClassItem(
              context: context,
              course: course,
              subtitle: 'Aula ${course.classroom}${_teacherText(course)}',
              isCurrent: course.isInProgress(now),
            ),
        ],

        if (courses.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Todas tus materias',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          for (final course in courses)
            _buildClassItem(
              context: context,
              course: course,
              subtitle:
                  '${course.scheduleText} • Aula ${course.classroom}${_teacherText(course)}',
            ),
        ],
      ],
    );
  }

  // La clase en curso; si no hay, la próxima de hoy; si no, ninguna
  Course? _pickFeaturedCourse(List<Course> todayCourses, DateTime now) {
    for (final course in todayCourses) {
      if (course.isInProgress(now)) return course;
    }
    for (final course in todayCourses) {
      if (course.isUpcoming(now)) return course;
    }
    return null;
  }

  String _teacherText(Course course) {
    return course.teacherName.isEmpty
        ? ''
        : ' • Docente: ${course.teacherName}';
  }

  // '14:30' es = 02
  String _hourText(String startTime) {
    final hour24 = int.parse(startTime.split(':')[0]);
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return hour12.toString().padLeft(2, '0');
  }

  // '14:30' es = '30 PM'
  String _periodText(String startTime) {
    final parts = startTime.split(':');
    final period = int.parse(parts[0]) >= 12 ? 'PM' : 'AM';
    return '${parts[1]} $period';
  }

  Widget _buildMessage(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      ),
    );
  }

  Widget _buildFeaturedCard(BuildContext context, Course course) {
    return Container(
      padding: const EdgeInsets.all(20.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            course.title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          if (course.teacherName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.co_present_outlined,
                  color: AppColors.textMuted,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Prof. ${course.teacherName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8.0),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.watch_later_outlined, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Horario',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        '${course.startTime} - ${course.endTime}  •  Aula ${course.classroom}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          CustomButton(
            text: 'Escanear QR de la clase',
            icon: Icons.qr_code_scanner,
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
            onPressed: () => context.push('/student/scan-qr'),
          ),
        ],
      ),
    );
  }

  Widget _buildClassItem({
    required BuildContext context,
    required Course course,
    required String subtitle,
    bool isCurrent = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: isCurrent ? AppColors.successSoft : AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  _hourText(course.startTime),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isCurrent
                        ? AppColors.primary
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  _periodText(course.startTime),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isCurrent ? AppColors.primary : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
