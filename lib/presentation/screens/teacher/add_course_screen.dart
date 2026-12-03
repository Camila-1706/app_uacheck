import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/validators.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/class_time.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:app_uacheck_1/config/helpers/csv_helper.dart';
import 'package:app_uacheck_1/config/helpers/student_import_helper.dart';
import 'package:app_uacheck_1/presentation/widgets/teacher/import_summary.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';

class AddCourseScreen extends ConsumerStatefulWidget {
  // Si llega una materia, la pantalla sirve para editarla
  final Course? courseToEdit;

  const AddCourseScreen({super.key, this.courseToEdit});
  @override
  ConsumerState<AddCourseScreen> createState() => _AddCourseScreenState();
}

class _AddCourseScreenState extends ConsumerState<AddCourseScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _groupController = TextEditingController();
  final _classroomController = TextEditingController();

  final Set<int> _selectedDays = {};
  // Hora de inicio y fin de cada día seleccionado. Ej: {3: '14:00', 5: '09:00'}
  final Map<int, String> _startTimes = {};
  final Map<int, String> _endTimes = {};

  static const _dayLabels = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  bool _saving = false;
  StudentImportResult? _importResult;

  bool get _isEditing => widget.courseToEdit != null;

  @override
  void initState() {
    super.initState();
    final course = widget.courseToEdit;
    if (course == null) return;

    // Al editar, el formulario empieza con los datos actuales
    _nameController.text = course.name;
    _codeController.text = course.code;
    _groupController.text = course.groupName;
    _classroomController.text = course.classroom;
    for (final classTime in course.schedule) {
      _selectedDays.add(classTime.day);
      _startTimes[classTime.day] = classTime.startTime;
      _endTimes[classTime.day] = classTime.endTime;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _groupController.dispose();
    _classroomController.dispose();
    super.dispose();
  }

  // Guarda la hora elegida en el mapa (de inicio o de fin) para ese día
  Future<void> _pickTime(Map<int, String> times, int day) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null) return;

    final hour = picked.hour.toString().padLeft(2, '0');
    final minute = picked.minute.toString().padLeft(2, '0');
    setState(() => times[day] = '$hour:$minute');
  }

  void _toggleDay(int day, bool selected) {
    setState(() {
      if (selected) {
        // El día nuevo copia el horario de otro día ya elegido (se puede cambiar)
        if (_selectedDays.isNotEmpty) {
          final otherDay = _selectedDays.first;
          if (_startTimes[otherDay] != null) {
            _startTimes[day] = _startTimes[otherDay]!;
          }
          if (_endTimes[otherDay] != null) {
            _endTimes[day] = _endTimes[otherDay]!;
          }
        }
        _selectedDays.add(day);
      } else {
        _selectedDays.remove(day);
        _startTimes.remove(day);
        _endTimes.remove(day);
      }
    });
  }

  Future<void> _pickCsv() async {
    try {
      final result = await StudentImportHelper.pickAndParse();
      if (result == null) return;

      if (!mounted) return;
      setState(() => _importResult = result);
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDays.isEmpty) {
      context.showMessage('Selecciona al menos un día de clase', error: true);
      return;
    }

    final days = _selectedDays.toList()..sort();
    for (final day in days) {
      if (_startTimes[day] == null || _endTimes[day] == null) {
        context.showMessage(
          'Elige la hora de inicio y de fin de cada día',
          error: true,
        );
        return;
      }
    }

    setState(() => _saving = true);

    try {
      final repo = ref.read(courseRepositoryProvider);
      final schedule = [
        for (final day in days)
          ClassTime(
            day: day,
            startTime: _startTimes[day]!,
            endTime: _endTimes[day]!,
          ),
      ];

      if (_isEditing) {
        await repo.updateCourse(
          courseId: widget.courseToEdit!.id,
          name: _nameController.text,
          code: _codeController.text,
          groupName: _groupController.text,
          classroom: _classroomController.text,
          schedule: schedule,
        );
        ref.invalidate(teacherCoursesProvider);
        if (!mounted) return;
        context.showMessage('Materia actualizada');
        context.pop();
        return;
      }

      final courseId = await repo.createCourse(
        name: _nameController.text,
        code: _codeController.text,
        groupName: _groupController.text,
        classroom: _classroomController.text,
        schedule: schedule,
      );

      var message = 'Materia guardada';
      final students = _importResult?.students ?? [];

      if (students.isNotEmpty) {
        try {
          final result = await repo.enrollStudents(
            courseId: courseId,
            students: students,
          );
          message = 'Materia guardada con ${result.total} estudiantes';
        } catch (e) {
          // La materia ya existe; solo falló la carga de estudiantes
          message =
              'Materia guardada, pero no se pudieron cargar los '
              'estudiantes: ${AppException.messageOf(e)}';
        }
      }

      ref.invalidate(teacherCoursesProvider);

      if (!mounted) return;
      context.showMessage(message);
      context.pop();
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildDayTimeRow(int day) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              _dayLabels[day - 1],
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.access_time, size: 18),
              label: Text(_startTimes[day] ?? 'Inicio'),
              onPressed: () => _pickTime(_startTimes, day),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.access_time_filled, size: 18),
              label: Text(_endTimes[day] ?? 'Fin'),
              onPressed: () => _pickTime(_endTimes, day),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        title: _isEditing ? 'Editar Materia' : 'Añadir Materia',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomTextField(
                    controller: _nameController,
                    label: 'Nombre',
                    hintText: 'Nombre de la materia',
                    prefixIcon: Icons.menu_book_outlined,
                    validator: (v) => Validators.required(v, 'El nombre'),
                  ),

                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: _groupController,
                          label: 'Grupo',
                          hintText: 'Ej. GR1',
                          prefixIcon: Icons.people_outlined,
                          validator: Validators.group,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: CustomTextField(
                          controller: _codeController,
                          label: 'Código (opcional)',
                          hintText: 'Ej. ISW-601',
                          prefixIcon: Icons.tag,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _classroomController,
                    label: 'Aula',
                    hintText: 'Ej. B-204',
                    prefixIcon: Icons.home_outlined,
                    validator: (v) => Validators.required(v, 'El aula'),
                  ),

                  const SizedBox(height: 14),
                  Text(
                    'Días de clase',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < _dayLabels.length; i++)
                        FilterChip(
                          label: Text(_dayLabels[i]),
                          // El día número es i + 1 (lunes = 1)
                          selected: _selectedDays.contains(i + 1),
                          onSelected: (selected) => _toggleDay(i + 1, selected),
                        ),
                    ],
                  ),

                  // Un renglón de horas por cada día elegido, en orden
                  for (final day in _selectedDays.toList()..sort())
                    _buildDayTimeRow(day),

                  if (!_isEditing) ...[
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Cargar estudiantes',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            '${_importResult?.students.length ?? 0} estudiantes cargados',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: AppColors.background,
                            child: Icon(
                              Icons.file_upload_outlined,
                              color: Theme.of(context).colorScheme.primary,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Sube el archivo institucional para vincular de\nforma inmediata a los cursantes.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 16),
                          CustomButton(
                            icon: Icons.menu_book_outlined,
                            text: _importResult == null
                                ? 'Subir CSV'
                                : 'Cambiar archivo',
                            isOutlined: true,
                            onPressed: _pickCsv,
                          ),
                          if (_importResult != null) ...[
                            const SizedBox(height: 8),
                            ImportSummary(result: _importResult!),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 32),

                  CustomButton(
                    icon: _isEditing ? Icons.save_outlined : Icons.add,
                    text: _saving
                        ? 'Guardando...'
                        : (_isEditing ? 'Guardar cambios' : 'Guardar materia'),
                    isLoading: _saving,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    onPressed: _saving ? null : _save,
                  ),

                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => context.pop(),
                      child: const Text(
                        'Cancelar y volver',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
