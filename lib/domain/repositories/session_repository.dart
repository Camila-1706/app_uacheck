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

  // Activa (devuelve el código que se emite) o desactiva el Bluetooth de la sesión
  Future<String?> setSessionBluetooth(
    String sessionId, {
    required bool enabled,
  });

  Future<void> endSession(String sessionId);

  Future<AttendanceSession> getSession(String sessionId);

  Future<List<SessionRecord>> getSessionRecords(String sessionId);

  // Devuelve 'present' o 'late'
  Future<String> markAttendanceByQr({
    required String sessionId,
    required String token,
    required double latitude,
    required double longitude,
    String? bluetoothCode, // null si no se buscó o no se encontró la señal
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
