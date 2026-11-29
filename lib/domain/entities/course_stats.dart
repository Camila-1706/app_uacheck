class SessionAttendance {
  final String sessionId;
  final DateTime date;
  final int presentCount;
  final int lateCount;

  const SessionAttendance({
    required this.sessionId,
    required this.date,
    required this.presentCount,
    required this.lateCount,
  });

  int get attendedCount => presentCount + lateCount;
}

class CourseStats {
  final int enrolledStudents;
  final List<SessionAttendance> sessions; // de la más antigua a la mas reciente

  const CourseStats({required this.enrolledStudents, required this.sessions});

  bool get hasSessions => sessions.isNotEmpty;

  int get expectedTotal => enrolledStudents * sessions.length;

  int get totalPresent {
    var total = 0;
    for (final session in sessions) {
      total += session.presentCount;
    }
    return total;
  }

  int get totalLate {
    var total = 0;
    for (final session in sessions) {
      total += session.lateCount;
    }
    return total;
  }

  // En cada sesión los inscritos que no asistieron nunca son menos de 0
  int get totalAbsent {
    var total = 0;
    for (final session in sessions) {
      final missing = enrolledStudents - session.attendedCount;
      if (missing > 0) total += missing;
    }
    return total;
  }

  int get attendancePercentage => _percentage(totalPresent + totalLate);
  int get absencePercentage => _percentage(totalAbsent);
  int get latePercentage => _percentage(totalLate);

  // Asistencia de una sola sesión, para las barras
  int sessionPercentage(SessionAttendance session) {
    if (enrolledStudents == 0) return 0;
    final percentage = (session.attendedCount * 100 / enrolledStudents).round();
    return percentage > 100 ? 100 : percentage;
  }

  int _percentage(int count) {
    if (expectedTotal == 0) return 0;
    return (count * 100 / expectedTotal).round();
  }
}
