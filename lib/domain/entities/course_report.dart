class ReportStudent {
  final String code;
  final String name;
  // Un estado por sesión, en el mismo orden que las fechas: 'present', 'late' o 'absent'
  final List<String> statuses;

  const ReportStudent({
    required this.code,
    required this.name,
    required this.statuses,
  });

  int get presentCount => _countStatus('present');
  int get lateCount => _countStatus('late');
  int get absentCount => _countStatus('absent');

  // Llegar tarde cuenta como asistencia
  int get attendancePercentage {
    if (statuses.isEmpty) return 0;
    return ((presentCount + lateCount) * 100 / statuses.length).round();
  }

  int _countStatus(String status) {
    var total = 0;
    for (final value in statuses) {
      if (value == status) total++;
    }
    return total;
  }
}

class CourseReport {
  final String courseTitle;
  final List<DateTime> sessionDates; // de la más antigua a la más reciente
  final List<ReportStudent> students;

  const CourseReport({
    required this.courseTitle,
    required this.sessionDates,
    required this.students,
  });

  bool get hasSessions => sessionDates.isNotEmpty;
}
