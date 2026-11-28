import '../entities/course_attendance.dart';

abstract class AttendanceDatasource {
  // La llave del mapa es el id de la materia
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse();
}
