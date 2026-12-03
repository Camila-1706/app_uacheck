import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/domain/entities/user.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/schedule_title.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/start_session_dialog.dart';

class HomeTeacherScreen extends ConsumerWidget {
  const HomeTeacherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final coursesAsync = ref.watch(teacherCoursesProvider);

    return Scaffold(
      appBar: CustomAppBar(
        trailing: CircleAvatar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          backgroundImage: user.photoUrl.isEmpty
              ? null
              : NetworkImage(user.photoUrl),
          child: user.photoUrl.isEmpty ? Text(user.initials) : null,
        ),
      ),
      body: SingleChildScrollView(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: coursesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => _buildError(ref, error),
              data: (courses) => _buildContent(context, ref, user, courses),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(
        indexActual: 0,
        isTeacher: true,
      ),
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
          onPressed: () => ref.invalidate(teacherCoursesProvider),
          child: const Text('Reintentar'),
        ),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
    List<Course> courses,
  ) {
    final now = DateTime.now();
    final todayCourses = Course.forToday(courses, now);
    final nextCourse = Course.currentOrNext(todayCourses, now);

    var todayStudents = 0;
    for (final course in todayCourses) {
      todayStudents += course.studentsCount;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          DateHelper.todayText(now).toUpperCase(),
          style: const TextStyle(
            color: AppColors.textMuted,
            fontWeight: FontWeight.bold,
            fontSize: 10.0,
          ),
        ),
        Text(
          '${DateHelper.greeting(now)}, ${user.firstName}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 15.0,
          ),
        ),
        const SizedBox(height: 15),

        _buildNextSessionCard(context, ref, nextCourse, now),

        const SizedBox(height: 15),
        Text(
          'Resumen del día',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: SummaryCard(
                color: AppColors.primaryOnDark,
                icono: Icons.calendar_today_outlined,
                iconColor: AppColors.primaryDark,
                descripcion: 'Clases hoy',
                valor: '${todayCourses.length}',
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: SummaryCard(
                color: AppColors.primaryOnDark,
                icono: Icons.check_circle_outline_sharp,
                iconColor: AppColors.primaryDark,
                descripcion: 'Asistencia',
                valor: '—',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SummaryCard(
                color: AppColors.primaryOnDark,
                icono: Icons.person_add_alt,
                iconColor: AppColors.primaryDark,
                descripcion: 'Alumnos',
                valor: '$todayStudents',
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),
        const Text('Cronograma de hoy'),
        const SizedBox(height: 10),
        if (todayCourses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Hoy no tienes clases.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final course in todayCourses)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ScheduleTitle(
                time: course.startTime,
                period: course.startPeriod,
                location: 'Aula ${course.classroom}',
                nombreAsignatura: course.title,
                inProgress: course.isInProgress(now),
              ),
            ),
      ],
    );
  }

  Widget _buildNextSessionCard(
    BuildContext context,
    WidgetRef ref,
    Course? course,
    DateTime now,
  ) {
    // Sin clases pendientes hoy
    if (course == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15.0),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          color: Theme.of(context).colorScheme.primary,
        ),
        child: const Text(
          'No tienes más clases por hoy',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16.0,
          ),
        ),
      );
    }

    final label = course.isInProgress(now)
        ? 'SESIÓN EN CURSO'
        : 'PRÓXIMA SESIÓN';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15.0),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        color: Theme.of(context).colorScheme.primary,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.primarySoft,
              fontWeight: FontWeight.bold,
              fontSize: 8.0,
            ),
          ),
          Text(
            course.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20.0,
            ),
          ),
          Row(
            children: [
              Icon(Icons.watch_later_outlined, color: AppColors.primarySoft),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${course.startTime} - ${course.endTime} · Aula ${course.classroom}',
                  style: TextStyle(color: AppColors.primarySoft, fontSize: 15.0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: AppColors.background,
            ),
            onPressed: () => startAttendanceSession(context, ref, course),
            icon: const Icon(Icons.play_circle_fill),
            label: const Text('Iniciar toma de asistencia'),
          ),
        ],
      ),
    );
  }
}
