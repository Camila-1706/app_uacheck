import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/domain/entities/course_attendance.dart';
import 'package:app_uacheck_1/domain/entities/user.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:app_uacheck_1/presentation/widgets/student/enrolled_course.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class HomeStudentScreen extends ConsumerWidget {
  const HomeStudentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final coursesAsync = ref.watch(studentCoursesProvider);

    // Si la asistencia falla o aún carga, se ve como vacía y no bloquea la pantalla
    final attendanceByCourse = ref
        .watch(studentAttendanceProvider)
        .maybeWhen(
          data: (map) => map,
          orElse: () => <String, CourseAttendance>{},
        );

    return Scaffold(
      appBar: const CustomAppBar(title: 'Inicio Estudiante'),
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
              data: (courses) =>
                  _buildContent(context, user, courses, attendanceByCourse),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(indexActual: 0),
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

  Widget _buildContent(
    BuildContext context,
    AppUser user,
    List<Course> courses,
    Map<String, CourseAttendance> attendanceByCourse,
  ) {
    final now = DateTime.now();
    final todayCourses = Course.forToday(courses, now);
    final currentOrNextCourse = Course.currentOrNext(todayCourses, now);

    // Totales de todas las materias juntas
    var totalSessions = 0;
    var attendedSessions = 0;
    for (final attendance in attendanceByCourse.values) {
      totalSessions += attendance.totalSessions;
      attendedSessions += attendance.attendedCount;
    }
    final generalPercentage = totalSessions == 0
        ? 0
        : (attendedSessions * 100 / totalSessions).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${DateHelper.greeting(now)},',
          style: const TextStyle(color: AppColors.textMuted),
        ),
        Text(
          user.fullName,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),

        const SizedBox(height: 14),
        _buildGeneralAttendanceCard(
          totalSessions,
          attendedSessions,
          generalPercentage,
        ),

        const SizedBox(height: 16),
        if (currentOrNextCourse == null)
          _buildNoClassCard(courses.isEmpty, todayCourses.isEmpty)
        else
          _buildNextClassCard(context, currentOrNextCourse, now),

        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Materias inscritas',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            Text(
              '${courses.length} materias',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),
        if (courses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Aún no estás matriculado en ninguna materia.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final course in courses)
            _buildEnrolledCourse(course, attendanceByCourse),
      ],
    );
  }

  EnrolledCourse _buildEnrolledCourse(
    Course course,
    Map<String, CourseAttendance> attendanceByCourse,
  ) {
    final attendance = attendanceByCourse[course.id];
    final percentage = (attendance != null && attendance.hasSessions)
        ? attendance.percentage
        : null;

    final subtitle = course.teacherName.isEmpty
        ? course.scheduleText
        : '${course.teacherName} · ${course.scheduleText}';

    return EnrolledCourse(
      title: course.title,
      subtitle: subtitle,
      percentage: percentage,
    );
  }

  String _attendanceMessage(int totalSessions, int percentage) {
    if (totalSessions == 0) return 'Aún no hay sesiones registradas';
    if (percentage >= 80) return '¡Vas muy bien este semestre!';
    return 'Cuida tu asistencia, vas por debajo del 80%';
  }

  Widget _buildGeneralAttendanceCard(
    int totalSessions,
    int attendedSessions,
    int percentage,
  ) {
    final detailText = totalSessions == 0
        ? 'Tu asistencia aparecerá cuando tus docentes inicien clases.'
        : '$attendedSessions asistencias de $totalSessions sesiones registradas.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.primaryDark,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CircularProgressIndicator(
                    value: totalSessions == 0
                        ? 0.0
                        : attendedSessions / totalSessions,
                    strokeWidth: 7,
                    color: Colors.greenAccent,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                Text(
                  totalSessions == 0 ? '—' : '$percentage%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ASISTENCIA GENERAL',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _attendanceMessage(totalSessions, percentage),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detailText,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoClassCard(bool hasNoCourses, bool hasNoClassesToday) {
    String message = 'Ya terminaron tus clases de hoy';
    if (hasNoCourses) {
      message = 'Aún no tienes materias matriculadas';
    } else if (hasNoClassesToday) {
      message = 'Hoy no tienes clases';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.primaryDark,
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildNextClassCard(
    BuildContext context,
    Course course,
    DateTime now,
  ) {
    final inProgress = course.isInProgress(now);
    final minutesLeft = course.minutesUntilStart(now);

    String chipText = '• Hoy a las ${course.startTime}';
    if (inProgress) {
      chipText = '• En curso';
    } else if (minutesLeft < 60) {
      chipText = '• En $minutesLeft min';
    }

    final subtitle = course.teacherName.isEmpty
        ? course.groupName
        : '${course.groupName} · Docente ${course.teacherName}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.primaryDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'CLASE ACTUAL O PRÓXIMA',
                style: TextStyle(
                  color: Colors.greenAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  chipText,
                  style: const TextStyle(
                    color: AppColors.warning,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            course.name,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.watch_later_outlined,
                  color: Colors.white70,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${course.startTime} - ${course.endTime} · Aula ${course.classroom}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            // Solo se puede escanear cuando la clase está en curso
            onTap: inProgress ? () => context.push('/student/scan-qr') : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                inProgress
                    ? 'Escanear QR de la clase'
                    : 'El registro abrirá al iniciar la clase',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
