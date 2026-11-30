import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/domain/entities/course_stats.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/report_exporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CourseStatsScreen extends ConsumerStatefulWidget {
  final String? initialCourseId;

  const CourseStatsScreen({super.key, this.initialCourseId});

  @override
  ConsumerState<CourseStatsScreen> createState() => _CourseStatsScreenState();
}

class _CourseStatsScreenState extends ConsumerState<CourseStatsScreen> {
  bool isExcelSelected = true;
  bool _exporting = false;
  String? _selectedCourseId; // materia elegida con el selector

  Future<void> _exportReport(Course course) async {
    setState(() => _exporting = true);

    try {
      final report = await ref
          .read(attendanceRepositoryProvider)
          .getCourseReport(course.id);

      if (!report.hasSessions) {
        if (mounted) {
          context.showMessage(
            'Aún no hay sesiones finalizadas para exportar.',
            error: true,
          );
        }
        return;
      }

      await ReportExporter.share(report: report, asExcel: isExcelSelected);
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showCoursePicker(List<Course> courses) async {
    final pickedCourseId = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final course in courses)
              ListTile(
                title: Text(course.title),
                subtitle: Text(
                  course.code.isEmpty ? course.scheduleText : course.code,
                ),
                onTap: () => Navigator.of(sheetContext).pop(course.id),
              ),
          ],
        ),
      ),
    );

    if (pickedCourseId == null || !mounted) return;
    setState(() => _selectedCourseId = pickedCourseId);
  }

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(teacherCoursesProvider);

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Estadísticas por materia',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: coursesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => _buildError(
                error,
                () => ref.invalidate(teacherCoursesProvider),
              ),
              data: (courses) => _buildContent(courses),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(
        indexActual: 2,
        isTeacher: true,
      ),
    );
  }

  Widget _buildError(Object error, VoidCallback onRetry) {
    return Column(
      children: [
        Text(
          AppException.messageOf(error),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.danger),
        ),
        TextButton(onPressed: onRetry, child: const Text('Reintentar')),
      ],
    );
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

  Widget _buildContent(List<Course> courses) {
    if (courses.isEmpty) {
      return _buildMessage('Aún no tienes materias para ver estadísticas.');
    }

    // Materia elegida con el selector; si no, la que llegó por la ruta
    // si no, la primera
    final wantedCourseId = _selectedCourseId ?? widget.initialCourseId;
    var selectedCourse = courses.first;
    for (final course in courses) {
      if (course.id == wantedCourseId) selectedCourse = course;
    }

    final statsAsync = ref.watch(courseStatsProvider(selectedCourse.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCourseHeader(courses, selectedCourse),
        const SizedBox(height: 20),
        const Text(
          'Formato de archivo',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    isExcelSelected = true;
                  });
                },
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Excel (.xlsx)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isExcelSelected
                      ? Colors.white
                      : AppColors.background,
                  foregroundColor: isExcelSelected
                      ? AppColors.primary
                      : AppColors.textMuted,
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    isExcelSelected = false;
                  });
                },
                icon: const Icon(Icons.description_outlined, size: 18),
                label: const Text('CSV'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: !isExcelSelected
                      ? Colors.white
                      : AppColors.background,
                  foregroundColor: !isExcelSelected
                      ? AppColors.primary
                      : AppColors.textMuted,
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CustomButton(
          text: isExcelSelected
              ? 'Exportar reporte (Excel)'
              : 'Exportar reporte (CSV)',
          icon: Icons.file_download_outlined,
          isOutlined: true,
          isLoading: _exporting,
          onPressed: _exporting ? null : () => _exportReport(selectedCourse),
        ),
        const SizedBox(height: 20),

        statsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _buildError(
            error,
            () => ref.invalidate(courseStatsProvider(selectedCourse.id)),
          ),
          data: (stats) => _buildStats(stats),
        ),
      ],
    );
  }

  Widget _buildCourseHeader(List<Course> courses, Course selectedCourse) {
    final detail = selectedCourse.code.isEmpty
        ? selectedCourse.groupName
        : selectedCourse.code;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: courses.length > 1 ? () => _showCoursePicker(courses) : null,
      child: Container(
        padding: const EdgeInsets.all(14.0),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.menu_book_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CURSO SELECCIONADO',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  Text(
                    selectedCourse.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '$detail - ${selectedCourse.studentsCount} estudiantes',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (courses.length > 1)
              const Icon(Icons.expand_more, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildStats(CourseStats stats) {
    if (!stats.hasSessions) {
      return _buildMessage(
        'Aún no hay sesiones finalizadas en esta materia.\n'
        'Las estadísticas aparecerán cuando termines tu primera sesión.',
      );
    }

    final lastSessions = stats.sessions.length > 6
        ? stats.sessions.sublist(stats.sessions.length - 6)
        : stats.sessions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                title: 'Asistencia',
                value: '${stats.attendancePercentage}%',
                detail: '${stats.totalPresent + stats.totalLate} registros',
                detailColor: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                title: 'Inasistencia',
                value: '${stats.absencePercentage}%',
                detail: '${stats.totalAbsent} registros',
                detailColor: AppColors.danger,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                title: 'Retardos',
                value: '${stats.latePercentage}%',
                detail: '${stats.totalLate} registros',
                detailColor: AppColors.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Asistencia por sesión',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Últimas ${lastSessions.length}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final session in lastSessions)
                    _buildBar(
                      '${session.date.day} ${DateHelper.shortMonth(session.date).toLowerCase()}',
                      stats.sessionPercentage(session).toDouble(),
                      isHighlighted: session == lastSessions.last,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16.0),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Distribución del semestre',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'sesiones',
                    style: TextStyle(color: AppColors.primary, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildProgressRow(
                label: 'Presentes',
                count: stats.totalPresent,
                total: stats.expectedTotal,
                color: AppColors.primaryDark,
              ),
              const SizedBox(height: 12),
              _buildProgressRow(
                label: 'Inasistencias',
                count: stats.totalAbsent,
                total: stats.expectedTotal,
                color: AppColors.danger,
              ),
              const SizedBox(height: 12),
              _buildProgressRow(
                label: 'Retardos',
                count: stats.totalLate,
                total: stats.expectedTotal,
                color: AppColors.warning,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'Datos consolidados hasta el ${DateHelper.todayText(DateTime.now())}',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String detail,
    required Color detailColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: TextStyle(
              color: detailColor,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(String label, double height, {bool isHighlighted = false}) {
    final barHeight = height < 4 ? 4.0 : height;

    return Column(
      children: [
        Container(
          width: 32,
          height: barHeight,
          decoration: BoxDecoration(
            color: isHighlighted ? AppColors.primaryDark : AppColors.background,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildProgressRow({
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final progress = total == 0 ? 0.0 : count / total;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12)),
            Text(
              '$count',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: progress,
          backgroundColor: AppColors.background,
          color: color,
          minHeight: 6,
        ),
      ],
    );
  }
}
