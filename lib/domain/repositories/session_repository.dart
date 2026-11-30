import '../entities/attendance_session.dart';
import '../entities/roster_entry.dart';
import '../entities/scan_result.dart';
import '../entities/session_record.dart';

abstract class SessionRepository {
  Future<String> startSession({
    required String courseId,
    required double latitude,
    required double longitude,
    required int lateAfterMinutes,
  });

  Future<String> rotateToken(String sessionId);

  Future<void> endSession(String sessionId);

  Future<AttendanceSession> getSession(String sessionId);

  Future<List<SessionRecord>> getSessionRecords(String sessionId);

  // Devuelve 'present' o 'late'
  Future<String> markAttendanceByQr({
    required String sessionId,
    required String token,
    required double latitude,
    required double longitude,
  });

  Future<String> createStudentQrToken();

  Future<ScanResult> markAttendanceByTeacherScan({
    required String sessionId,
    required String token,
  });

  Future<void> setAttendanceManually({
    required String sessionId,
    required String studentCode,
    required String status,
  });

  Future<List<RosterEntry>> getSessionRoster(String sessionId);
}
