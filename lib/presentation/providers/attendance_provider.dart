import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/course_attendance.dart';
import 'repository_providers.dart';

final studentAttendanceProvider =
    FutureProvider.autoDispose<Map<String, CourseAttendance>>((ref) {
      return ref
          .watch(attendanceRepositoryProvider)
          .getStudentAttendanceByCourse();
    });
