class AttendanceRecord {
  final String sessionId;
  final String courseId;
  final String courseTitle;
  final int sessionNumber;
  final DateTime sessionDate;
  final DateTime? markedAt; // null = no registro la asistencia
  final String status; // 'present', 'late' o 'absent'

  const AttendanceRecord({
    required this.sessionId,
    required this.courseId,
    required this.courseTitle,
    required this.sessionNumber,
    required this.sessionDate,
    required this.markedAt,
    required this.status,
  });

  // Los textos que entiende el widget AttendanceStudent
  String get statusLabel {
    if (status == 'present') return 'Presente';
    if (status == 'late') return 'Tarde';
    return 'Ausente';
  }
}
