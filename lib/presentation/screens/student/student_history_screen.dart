import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/attendance_record.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_attendance_student.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class StudentHistoryScreen extends ConsumerStatefulWidget {
  const StudentHistoryScreen({super.key});

  @override
  ConsumerState<StudentHistoryScreen> createState() =>
      _StudentHistoryScreenState();
}

class _StudentHistoryScreenState extends ConsumerState<StudentHistoryScreen> {
  int _selectedFilter = 0; // 0 = Todas, 1 = Este mes, 2 = Por materia
  String? _selectedCourseId;

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(studentHistoryProvider);

    return Scaffold(
      appBar: const CustomAppBar(title: 'Historial'),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: historyAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => _buildError(error),
              data: (records) => _buildContent(context, records),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(indexActual: 2),
    );
  }

  Widget _buildError(Object error) {
    return Column(
      children: [
        Text(
          AppException.messageOf(error),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.danger),
        ),
        TextButton(
          onPressed: () => ref.invalidate(studentHistoryProvider),
          child: const Text('Reintentar'),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, List<AttendanceRecord> records) {
    final now = DateTime.now();

    final courseTitles = <String, String>{};
    for (final record in records) {
      courseTitles[record.courseId] = record.courseTitle;
    }

    // Aplico el filtro que sea elegido
    var visibleRecords = records;
    String? selectedCourseId;

    if (_selectedFilter == 1) {
      visibleRecords = records.where((record) {
        return record.sessionDate.year == now.year &&
            record.sessionDate.month == now.month;
      }).toList();
    } else if (_selectedFilter == 2 && courseTitles.isNotEmpty) {
      selectedCourseId = courseTitles.containsKey(_selectedCourseId)
          ? _selectedCourseId!
          : courseTitles.keys.first;
      visibleRecords = records
          .where((record) => record.courseId == selectedCourseId)
          .toList();
    }

    var presentCount = 0;
    var lateCount = 0;
    var absentCount = 0;
    for (final record in visibleRecords) {
      if (record.status == 'present') {
        presentCount++;
      } else if (record.status == 'late') {
        lateCount++;
      } else {
        absentCount++;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4.0),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _buildFilterTab('Todas', 0),
              _buildFilterTab('Este mes', 1),
              _buildFilterTab('Por materia', 2),
            ],
          ),
        ),

        if (selectedCourseId != null) ...[
          const SizedBox(height: 12),
          DropdownButton<String>(
            isExpanded: true,
            value: selectedCourseId,
            items: [
              for (final entry in courseTitles.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) => setState(() => _selectedCourseId = value),
          ),
        ],

        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCounter('$presentCount', 'Presentes', AppColors.primary),
              _buildCounter('$lateCount', 'Tardes', AppColors.warning),
              _buildCounter('$absentCount', 'Ausencias', AppColors.danger),
            ],
          ),
        ),

        const SizedBox(height: 22),
        Text(
          'Registro cronológico',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 12),

        if (visibleRecords.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                records.isEmpty
                    ? 'Aún no tienes asistencias registradas.'
                    : 'No hay registros con este filtro.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
          )
        else
          for (final record in visibleRecords)
            AttendanceStudent(
              day: record.sessionDate.day.toString().padLeft(2, '0'),
              month: DateHelper.shortMonth(record.sessionDate),
              name: record.courseTitle,
              subtitle: record.markedAt == null
                  ? 'Sesión ${record.sessionNumber} · sin registro'
                  : 'Sesión ${record.sessionNumber} · ${DateHelper.timeText(record.markedAt!)}',
              estado: record.statusLabel,
            ),
      ],
    );
  }

  Widget _buildFilterTab(String label, int index) {
    final bool isSelected = _selectedFilter == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilter = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? AppColors.primary : AppColors.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCounter(String count, String label, Color color) {
    return Column(
      children: [
        Text(
          count,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}
