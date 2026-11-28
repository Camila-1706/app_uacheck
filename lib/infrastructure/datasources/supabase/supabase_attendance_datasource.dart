import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/helpers/app_exception.dart';
import '../../../domain/datasources/attendance_datasource.dart';
import '../../../domain/entities/course_attendance.dart';

class SupabaseAttendanceDatasource implements AttendanceDatasource {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse() async {
    try {
      final sessionRows = await _client
          .from('sessions')
          .select('id, course_id');
      final attendanceRows = await _client
          .from('attendances')
          .select('session_id, status');

      // id de sesión, es id de materia, y total de sesiones por materia
      final courseOfSession = <String, String>{};
      final totalSessions = <String, int>{};
      for (final row in sessionRows) {
        final sessionId = row['id'] as String;
        final courseId = row['course_id'] as String;
        courseOfSession[sessionId] = courseId;
        totalSessions[courseId] = (totalSessions[courseId] ?? 0) + 1;
      }

      // Cuantas veces estuvo presente o tarde en cada materia
      final presentCount = <String, int>{};
      final lateCount = <String, int>{};
      for (final row in attendanceRows) {
        final courseId = courseOfSession[row['session_id'] as String];
        if (courseId == null) continue;

        final status = row['status'] as String;
        if (status == 'present') {
          presentCount[courseId] = (presentCount[courseId] ?? 0) + 1;
        } else if (status == 'late') {
          lateCount[courseId] = (lateCount[courseId] ?? 0) + 1;
        }
      }

      final result = <String, CourseAttendance>{};
      for (final courseId in totalSessions.keys) {
        result[courseId] = CourseAttendance(
          courseId: courseId,
          totalSessions: totalSessions[courseId]!,
          presentCount: presentCount[courseId] ?? 0,
          lateCount: lateCount[courseId] ?? 0,
        );
      }
      return result;
    } on PostgrestException catch (e) {
      debugPrint('Error leyendo asistencia: ${e.code} - ${e.message}');
      throw const AppException('No se pudo cargar tu asistencia.');
    } catch (e) {
      debugPrint('Error de red leyendo asistencia: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }
}
