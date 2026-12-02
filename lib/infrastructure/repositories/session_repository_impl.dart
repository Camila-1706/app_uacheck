import '../../config/helpers/app_exception.dart';
import '../../domain/datasources/session_datasource.dart';
import '../../domain/entities/attendance_session.dart';
import '../../domain/entities/roster_entry.dart';
import '../../domain/entities/scan_result.dart';
import '../../domain/entities/session_record.dart';
import '../../domain/repositories/session_repository.dart';

class SessionRepositoryImpl implements SessionRepository {
  final SessionDatasource datasource;
  SessionRepositoryImpl(this.datasource);

  @override
  Future<String> startSession({
    required String courseId,
    required double latitude,
    required double longitude,
    required int lateAfterMinutes,
  }) {
    // Regla: la tolerancia de tarde va de 0 a 120 minutos
    if (lateAfterMinutes < 0 || lateAfterMinutes > 120) {
      throw const AppException(
        'La tolerancia debe estar entre 0 y 120 minutos.',
      );
    }
    return datasource.startSession(
      courseId: courseId,
      latitude: latitude,
      longitude: longitude,
      lateAfterMinutes: lateAfterMinutes,
    );
  }

  @override
  Future<String> rotateToken(String sessionId) =>
      datasource.rotateToken(sessionId);

  @override
  Future<String?> setSessionBluetooth(
    String sessionId, {
    required bool enabled,
  }) => datasource.setSessionBluetooth(sessionId, enabled: enabled);
  @override
  Future<void> endSession(String sessionId) => datasource.endSession(sessionId);

  @override
  Future<AttendanceSession> getSession(String sessionId) =>
      datasource.getSession(sessionId);

  @override
  Future<List<SessionRecord>> getSessionRecords(String sessionId) =>
      datasource.getSessionRecords(sessionId);

  @override
  Future<String> markAttendanceByQr({
    required String sessionId,
    required String token,
    required double latitude,
    required double longitude,
    String? bluetoothCode,
  }) => datasource.markAttendanceByQr(
    sessionId: sessionId,
    token: token,
    latitude: latitude,
    longitude: longitude,
    bluetoothCode: bluetoothCode,
  );

  @override
  Future<String> createStudentQrToken() => datasource.createStudentQrToken();

  @override
  Future<ScanResult> markAttendanceByTeacherScan({
    required String sessionId,
    required String token,
  }) => datasource.markAttendanceByTeacherScan(
    sessionId: sessionId,
    token: token,
  );

  @override
  Future<void> setAttendanceManually({
    required String sessionId,
    required String studentCode,
    required String status,
  }) {
    //solo estos tres estados existen
    const validStatuses = ['present', 'late', 'absent'];
    if (!validStatuses.contains(status)) {
      throw const AppException('Estado de asistencia no válido.');
    }
    return datasource.setAttendanceManually(
      sessionId: sessionId,
      studentCode: studentCode,
      status: status,
    );
  }

  @override
  Future<List<RosterEntry>> getSessionRoster(String sessionId) =>
      datasource.getSessionRoster(sessionId);
}
