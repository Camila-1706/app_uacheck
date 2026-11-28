import '../entities/course_attendance.dart';

abstract class AttendanceRepository {
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse();
}
