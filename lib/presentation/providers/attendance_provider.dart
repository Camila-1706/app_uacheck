import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/attendance_record.dart';
import '../../domain/entities/course_attendance.dart';
import '../../domain/entities/course_stats.dart';
import 'repository_providers.dart';

final studentAttendanceProvider =
    FutureProvider.autoDispose<Map<String, CourseAttendance>>((ref) {
      return ref
          .watch(attendanceRepositoryProvider)
          .getStudentAttendanceByCourse();
    });

final studentHistoryProvider =
    FutureProvider.autoDispose<List<AttendanceRecord>>((ref) {
      return ref.watch(attendanceRepositoryProvider).getStudentHistory();
    });

final courseStatsProvider = FutureProvider.autoDispose
    .family<CourseStats, String>((ref, courseId) {
      return ref.watch(attendanceRepositoryProvider).getCourseStats(courseId);
    });
