class AttendanceSession {
  final String id;
  final String courseId;
  final String courseTitle;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int lateAfterMinutes;
  final int totalStudents;

  const AttendanceSession({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.startedAt,
    required this.endedAt,
    required this.lateAfterMinutes,
    required this.totalStudents,
  });

  bool get isOpen => endedAt == null;
}