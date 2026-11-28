class CourseAttendance {
  final String courseId;
  final int totalSessions;
  final int presentCount;
  final int lateCount;

  const CourseAttendance({
    required this.courseId,
    required this.totalSessions,
    required this.presentCount,
    required this.lateCount,
  });

  // Llegar tarde cuenta como asistencia
  int get attendedCount => presentCount + lateCount;

  bool get hasSessions => totalSessions > 0;

  int get percentage {
    if (totalSessions == 0) return 0;
    return (attendedCount * 100 / totalSessions).round();
  }
}
