import '../entities/attendance_record.dart';
import '../entities/course_attendance.dart';

abstract class AttendanceRepository {
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse();

  Future<List<AttendanceRecord>> getStudentHistory();
}
