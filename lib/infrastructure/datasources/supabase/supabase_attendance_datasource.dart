import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/helpers/app_exception.dart';
import '../../../domain/datasources/attendance_datasource.dart';
import '../../../domain/entities/course_attendance.dart';
import '../../../domain/entities/attendance_record.dart';
import '../../../domain/entities/course_report.dart';
import '../../../domain/entities/course_stats.dart';

class SupabaseAttendanceDatasource implements AttendanceDatasource {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<Map<String, CourseAttendance>> getStudentAttendanceByCourse() async {
    try {
      final sessionRows = await _client
          .from('sessions')
          .select('id, course_id, ended_at');
      final attendanceRows = await _client
          .from('attendances')
          .select('session_id, status');

      // id de sesión, es id de materia, y total de sesiones por materia
      final courseOfSession = <String, String>{};
      final totalSessions = <String, int>{};
      for (final row in sessionRows) {
        if (row['ended_at'] == null) continue; // solo cuentan las finalizadas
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

  @override
  Future<CourseStats> getCourseStats(String courseId) async {
    try {
      final enrollmentRows = await _client
          .from('enrollments')
          .select('student_code')
          .eq('course_id', courseId);

      final sessionRows = await _client
          .from('sessions')
          .select('id, started_at, ended_at')
          .eq('course_id', courseId)
          .order('started_at');

      // Solo cuentan las sesiones finalizadas
      final sessionIds = <String>[];
      final sessionDates = <String, DateTime>{};
      for (final row in sessionRows) {
        if (row['ended_at'] == null) continue;
        final sessionId = row['id'] as String;
        sessionIds.add(sessionId);
        sessionDates[sessionId] = DateTime.parse(row['started_at'] as String)
            .toLocal();
      }

      final presentBySession = <String, int>{};
      final lateBySession = <String, int>{};

      if (sessionIds.isNotEmpty) {
        final attendanceRows = await _client
            .from('attendances')
            .select('session_id, status')
            .inFilter('session_id', sessionIds);

        for (final row in attendanceRows) {
          final sessionId = row['session_id'] as String;
          final status = row['status'] as String;
          if (status == 'present') {
            presentBySession[sessionId] =
                (presentBySession[sessionId] ?? 0) + 1;
          } else if (status == 'late') {
            lateBySession[sessionId] = (lateBySession[sessionId] ?? 0) + 1;
          }
        }
      }

      final sessions = <SessionAttendance>[];
      for (final sessionId in sessionIds) {
        sessions.add(
          SessionAttendance(
            sessionId: sessionId,
            date: sessionDates[sessionId]!,
            presentCount: presentBySession[sessionId] ?? 0,
            lateCount: lateBySession[sessionId] ?? 0,
          ),
        );
      }

      return CourseStats(
        enrolledStudents: enrollmentRows.length,
        sessions: sessions,
      );
    } on PostgrestException catch (e) {
      debugPrint('Error leyendo estadísticas: ${e.code} - ${e.message}');
      throw const AppException('No se pudieron cargar las estadísticas.');
    } catch (e) {
      debugPrint('Error de red leyendo estadísticas: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }

  @override
  Future<List<AttendanceRecord>> getStudentHistory() async {
    try {
      // RLS: solo las sesiones de sus materias y sus propias asistencias
      final sessionRows = await _client
          .from('sessions')
          .select(
            'id, course_id, started_at, ended_at, courses(name, group_name)',
          )
          .order('started_at');
      final attendanceRows = await _client
          .from('attendances')
          .select('session_id, status, marked_at');

      // Estado y hora de marcado de cada sesión donde sí registró
      final statusBySession = <String, String>{};
      final markedAtBySession = <String, DateTime>{};
      for (final row in attendanceRows) {
        final sessionId = row['session_id'] as String;
        statusBySession[sessionId] = row['status'] as String;
        markedAtBySession[sessionId] = DateTime.parse(
          row['marked_at'] as String,
        ).toLocal();
      }

      // Las sesiones llegan de la más antigua a la más reciente,
      // así que el contador por materia da el número de sesión
      final sessionCounterByCourse = <String, int>{};
      final records = <AttendanceRecord>[];

      for (final row in sessionRows) {
        if (row['ended_at'] == null) continue;

        final sessionId = row['id'] as String;
        final courseId = row['course_id'] as String;
        sessionCounterByCourse[courseId] =
            (sessionCounterByCourse[courseId] ?? 0) + 1;

        final course = row['courses'];
        final courseTitle = course is Map
            ? '${course['name']} - ${course['group_name']}'
            : 'Materia';

        records.add(
          AttendanceRecord(
            sessionId: sessionId,
            courseId: courseId,
            courseTitle: courseTitle,
            sessionNumber: sessionCounterByCourse[courseId]!,
            sessionDate: DateTime.parse(row['started_at'] as String).toLocal(),
            markedAt: markedAtBySession[sessionId],
            // sin registro en una sesión finalizada = ausente
            status: statusBySession[sessionId] ?? 'absent',
          ),
        );
      }

      // Primero las más recientes
      return records.reversed.toList();
    } on PostgrestException catch (e) {
      debugPrint('Error leyendo historial: ${e.code} - ${e.message}');
      throw const AppException('No se pudo cargar tu historial.');
    } catch (e) {
      debugPrint('Error de red leyendo historial: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }

  @override
  Future<CourseReport> getCourseReport(String courseId) async {
    try {
      final courseRow = await _client
          .from('courses')
          .select('name, group_name')
          .eq('id', courseId)
          .single();
      final courseTitle = '${courseRow['name']} - ${courseRow['group_name']}';

      final enrollmentRows = await _client
          .from('enrollments')
          .select('student_code, student_name')
          .eq('course_id', courseId)
          .order('student_name');

      final sessionRows = await _client
          .from('sessions')
          .select('id, started_at, ended_at')
          .eq('course_id', courseId)
          .order('started_at');

      // Solo cuentan las sesiones finalizadas
      final sessionIds = <String>[];
      final sessionDates = <DateTime>[];
      for (final row in sessionRows) {
        if (row['ended_at'] == null) continue;
        sessionIds.add(row['id'] as String);
        sessionDates.add(DateTime.parse(row['started_at'] as String).toLocal());
      }

      // id de sesión -> (código del estudiante -> estado)
      final statusBySessionAndCode = <String, Map<String, String>>{};
      if (sessionIds.isNotEmpty) {
        final attendanceRows = await _client
            .from('attendances')
            .select('session_id, status, users(code)')
            .inFilter('session_id', sessionIds);

        for (final row in attendanceRows) {
          final user = row['users'];
          if (user is! Map) continue;

          final sessionId = row['session_id'] as String;
          final statusesOfSession =
              statusBySessionAndCode[sessionId] ?? <String, String>{};
          statusesOfSession[user['code'] as String] = row['status'] as String;
          statusBySessionAndCode[sessionId] = statusesOfSession;
        }
      }

      final students = <ReportStudent>[];
      for (final row in enrollmentRows) {
        final code = row['student_code'] as String;

        final statuses = <String>[];
        for (final sessionId in sessionIds) {
          // Sin registro en una sesión finalizada = ausente
          statuses.add(statusBySessionAndCode[sessionId]?[code] ?? 'absent');
        }

        students.add(
          ReportStudent(
            code: code,
            name: row['student_name'] as String? ?? '',
            statuses: statuses,
          ),
        );
      }

      return CourseReport(
        courseTitle: courseTitle,
        sessionDates: sessionDates,
        students: students,
      );
    } on PostgrestException catch (e) {
      debugPrint('Error armando reporte: ${e.code} - ${e.message}');
      throw const AppException('No se pudo generar el reporte.');
    } catch (e) {
      debugPrint('Error de red armando reporte: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }
}
