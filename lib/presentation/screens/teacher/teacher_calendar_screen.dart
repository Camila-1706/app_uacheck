import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class TeacherCalendarScreen extends ConsumerStatefulWidget {
  const TeacherCalendarScreen({super.key});

  @override
  ConsumerState<TeacherCalendarScreen> createState() =>
      _TeacherCalendarScreenState();
}

class _TeacherCalendarScreenState extends ConsumerState<TeacherCalendarScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final coursesAsync = ref.watch(teacherCoursesProvider);

    return Scaffold(
      appBar: const CustomAppBar(title: 'Calendario', showBackButton: true),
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
          data: (courses) => _buildContent(courses),
        ),
      ),
    );
  }

  Widget _buildContent(List<Course> courses) {
    // Las materias que se dictan el día de la semana elegido
    final dayCourses = Course.forToday(courses, _selectedDate);
    final today = DateTime.now();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: CalendarDatePicker(
            initialDate: _selectedDate,
            firstDate: DateTime(today.year - 1),
            lastDate: DateTime(today.year + 1, 12, 31),
            onDateChanged: (date) => setState(() => _selectedDate = date),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Clases del ${DateHelper.longDate(_selectedDate)}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 12),
        if (dayCourses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No tienes clases este día.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ),
        for (final course in dayCourses) _buildCourseItem(course),
      ],
    );
  }

  Widget _buildCourseItem(Course course) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        onTap: () => context.push('/teacher/course/${course.id}'),
        leading: CircleAvatar(
          backgroundColor: AppColors.successSoft,
          child: Icon(Icons.menu_book_rounded, color: AppColors.primary),
        ),
        title: Text(
          course.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        subtitle: Text(
          '${course.startTime} - ${course.endTime} · Aula ${course.classroom}',
          style: const TextStyle(color: AppColors.textMuted),
        ),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
      ),
    );
  }
}
