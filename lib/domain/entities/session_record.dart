class SessionRecord {
  final String studentCode;
  final String studentName;
  final String status; // 'present', 'late' o 'absent'
  final DateTime markedAt;

  const SessionRecord({
    required this.studentCode,
    required this.studentName,
    required this.status,
    required this.markedAt,
  });

  String get statusLabel {
    if (status == 'present') return 'Presente';
    if (status == 'late') return 'Tarde';
    return 'Ausente';
  }
}
