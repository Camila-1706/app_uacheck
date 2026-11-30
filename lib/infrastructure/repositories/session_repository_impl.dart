import '../../config/helpers/app_exception.dart';
import '../../domain/datasources/session_datasource.dart';
import '../../domain/entities/attendance_session.dart';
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
  }) => datasource.markAttendanceByQr(
    sessionId: sessionId,
    token: token,
    latitude: latitude,
    longitude: longitude,
  );
}
