import 'package:app_uacheck_1/domain/entities/enroll_result.dart';
import 'package:app_uacheck_1/domain/entities/enrolled_student.dart';
import 'package:app_uacheck_1/domain/entities/imported_student.dart';

import '../../config/helpers/app_exception.dart';
import '../../config/helpers/validators.dart';
import '../../domain/datasources/course_datasource.dart';
import '../../domain/entities/class_time.dart';
import '../../domain/entities/course.dart';
import '../../domain/repositories/course_repository.dart';

class CourseRepositoryImpl implements CourseRepository {
  final CourseDatasource datasource;
  CourseRepositoryImpl(this.datasource);

  @override
  Future<List<Course>> getTeacherCourses() => datasource.getTeacherCourses();

  @override
  Future<String> createCourse({
    required String name,
    required String code,
    required String groupName,
    required String classroom,
    required List<ClassTime> schedule,
  }) async {
    _checkSchedule(schedule);
    return datasource.createCourse(
      name: name,
      code: code,
      groupName: groupName,
      classroom: classroom,
      schedule: schedule,
    );
  }

  @override
  Future<void> updateCourse({
    required String courseId,
    required String name,
    required String code,
    required String groupName,
    required String classroom,
    required List<ClassTime> schedule,
  }) async {
    _checkSchedule(schedule);

    await datasource.updateCourse(
      courseId: courseId,
      name: name,
      code: code,
      groupName: groupName,
      classroom: classroom,
      schedule: schedule,
    );
  }

  @override
  Future<void> deleteCourse(String courseId) =>
      datasource.deleteCourse(courseId);

  // Mismas reglas al crear y al editar
  void _checkSchedule(List<ClassTime> schedule) {
    if (schedule.isEmpty) {
      throw const AppException('Selecciona al menos un día de clase.');
    }

    // Cada día debe tener su hora de inicio antes que la de fin
    for (final classTime in schedule) {
      final rangeError = Validators.timeRange(
        classTime.startTime,
        classTime.endTime,
      );
      if (rangeError != null) throw AppException(rangeError);
    }
  }

  @override
  Future<List<Course>> getStudentCourses() => datasource.getStudentCourses();

  @override
  Future<List<EnrolledStudent>> getCourseStudents(String courseId) =>
      datasource.getCourseStudents(courseId);

  @override
  Future<void> removeStudent({
    required String courseId,
    required String studentCode,
  }) => datasource.removeStudent(courseId: courseId, studentCode: studentCode);

  @override
  Future<EnrollResult> enrollStudents({
    required String courseId,
    required List<ImportedStudent> students,
  }) async {
    final byCode = <String, ImportedStudent>{};
    for (final student in students) {
      if (Validators.userCode(student.code) == null) {
        byCode[student.code] = student;
      }
    }

    if (byCode.isEmpty) {
      throw const AppException('No hay estudiantes válidos para matricular.');
    }

    return datasource.enrollStudents(
      courseId: courseId,
      students: byCode.values.toList(),
    );
  }
}
