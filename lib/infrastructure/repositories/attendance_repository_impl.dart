import '../../domain/datasources/attendance_datasource.dart';
import '../../domain/entities/attendance_record.dart';
import '../../domain/entities/course_attendance.dart';
import '../../domain/entities/course_report.dart';
import '../../domain/entities/course_stats.dart';
import '../../domain/repositories/attendance_repository.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  final AttendanceDatasource datasource;
  AttendanceRepositoryImpl(this.datasource);

  @override
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse() =>
      datasource.getStudentAttendanceByCourse();

  @override
  Future<List<AttendanceRecord>> getStudentHistory() =>
      datasource.getStudentHistory();

  @override
  Future<CourseStats> getCourseStats(String courseId) =>
      datasource.getCourseStats(courseId);

  @override
  Future<CourseReport> getCourseReport(String courseId) =>
      datasource.getCourseReport(courseId);
}
