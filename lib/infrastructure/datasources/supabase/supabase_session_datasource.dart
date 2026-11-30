import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/helpers/app_exception.dart';
import '../../../domain/datasources/session_datasource.dart';
import '../../../domain/entities/attendance_session.dart';
import '../../../domain/entities/session_record.dart';

class SupabaseSessionDatasource implements SessionDatasource {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<String> startSession({
    required String courseId,
    required double latitude,
    required double longitude,
    required int lateAfterMinutes,
  }) async {
    try {
      final sessionId = await _client.rpc(
        'start_session',
        params: {
          'p_course_id': courseId,
          'p_latitude': latitude,
          'p_longitude': longitude,
          'p_late_after_minutes': lateAfterMinutes,
        },
      );
      return sessionId as String;
    } catch (e) {
      throw _toAppException(e);
    }
  }

  @override
  Future<String> rotateToken(String sessionId) async {
    try {
      final token = await _client.rpc(
        'rotate_session_token',
        params: {'p_session_id': sessionId},
      );
      return token as String;
    } catch (e) {
      throw _toAppException(e);
    }
  }

  @override
  Future<void> endSession(String sessionId) async {
    try {
      await _client.rpc('end_session', params: {'p_session_id': sessionId});
    } catch (e) {
      throw _toAppException(e);
    }
  }

  @override
  Future<AttendanceSession> getSession(String sessionId) async {
    try {
      final row = await _client
          .from('sessions')
          .select(
            'id, course_id, started_at, ended_at, late_after_minutes, courses(name, group_name)',
          )
          .eq('id', sessionId)
          .single();

      final courseId = row['course_id'] as String;
      final enrollmentRows = await _client
          .from('enrollments')
          .select('student_code')
          .eq('course_id', courseId);

      final course = row['courses'];
      final courseTitle = course is Map
          ? '${course['name']} - ${course['group_name']}'
          : 'Materia';
      final endedAt = row['ended_at'];

      return AttendanceSession(
        id: row['id'] as String,
        courseId: courseId,
        courseTitle: courseTitle,
        startedAt: DateTime.parse(row['started_at'] as String).toLocal(),
        endedAt: endedAt == null
            ? null
            : DateTime.parse(endedAt as String).toLocal(),
        lateAfterMinutes: row['late_after_minutes'] as int,
        totalStudents: enrollmentRows.length,
      );
    } catch (e) {
      throw _toAppException(e);
    }
  }

  @override
  Future<List<SessionRecord>> getSessionRecords(String sessionId) async {
    try {
      final rows = await _client
          .from('attendances')
          .select('status, marked_at, users(code, full_name)')
          .eq('session_id', sessionId)
          .order('marked_at', ascending: false);

      return rows.map((row) {
        final user = row['users'];
        return SessionRecord(
          studentCode: user is Map ? user['code'] as String : '',
          studentName: user is Map ? user['full_name'] as String : '',
          status: row['status'] as String,
          markedAt: DateTime.parse(row['marked_at'] as String).toLocal(),
        );
      }).toList();
    } catch (e) {
      throw _toAppException(e);
    }
  }

  AppException _toAppException(Object error) {
    if (error is PostgrestException) {
      debugPrint('Error de sesión: ${error.code} - ${error.message}');
      return AppException(_message(error));
    }
    debugPrint('Error de red en sesión: $error');
    return const AppException(
      'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
    );
  }

  String _message(PostgrestException e) {
    // P0001 = los errores que escribimos en las funciones SQL: ya vienen listos para mostrar
    if (e.code == 'P0001') return e.message;
    if (e.code == '23505')
      return 'Ya registraste tu asistencia en esta sesión.';
    if (e.code == '42501') return 'No tienes permiso para esta operación.';
    // PGRST202 / 42883 = la función no existe en Supabase
    if (e.code == 'PGRST202' || e.code == '42883') {
      return 'Faltan las funciones en Supabase. Ejecuta el SQL de sesiones con QR.';
    }
    return 'No se pudo completar la operación de la sesión.';
  }

  @override
  Future<String> markAttendanceByQr({
    required String sessionId,
    required String token,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final status = await _client.rpc(
        'mark_attendance_by_qr',
        params: {
          'p_session_id': sessionId,
          'p_token': token,
          'p_latitude': latitude,
          'p_longitude': longitude,
        },
      );
      return status as String;
    } catch (e) {
      throw _toAppException(e);
    }
  }
}
