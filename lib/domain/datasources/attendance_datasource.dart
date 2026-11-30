import '../entities/course_attendance.dart';
import '../entities/attendance_record.dart';
import '../entities/course_report.dart';
import '../entities/course_stats.dart';

abstract class AttendanceDatasource {
  // La llave del mapa es el id de la materia
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse();
  Future<List<AttendanceRecord>> getStudentHistory();
  Future<CourseStats> getCourseStats(String courseId);
  Future<CourseReport> getCourseReport(String courseId);
}
