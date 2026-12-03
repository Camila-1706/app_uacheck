import 'package:app_uacheck_1/domain/entities/enroll_result.dart';
import 'package:app_uacheck_1/domain/entities/enrolled_student.dart';
import 'package:app_uacheck_1/domain/entities/imported_student.dart';

import '../entities/class_time.dart';
import '../entities/course.dart';

// Reglas de negocio de las materias.
abstract class CourseRepository {
  Future<List<Course>> getTeacherCourses();
  Future<List<Course>> getStudentCourses();

  // Crea la materia y devuelve su id
  Future<String> createCourse({
    required String name,
    required String code,
    required String groupName,
    required String classroom,
    required List<ClassTime> schedule,
  });

  // Cambia los datos de una materia que ya existe
  Future<void> updateCourse({
    required String courseId,
    required String name,
    required String code,
    required String groupName,
    required String classroom,
    required List<ClassTime> schedule,
  });

  // Borra la materia con sus matrículas, sesiones y asistencias
  Future<void> deleteCourse(String courseId);

  Future<EnrollResult> enrollStudents({
    required String courseId,
    required List<ImportedStudent> students,
  });

  Future<List<EnrolledStudent>> getCourseStudents(String courseId);

  Future<void> removeStudent({
    required String courseId,
    required String studentCode,
  });
}
