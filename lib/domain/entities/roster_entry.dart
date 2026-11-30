class RosterEntry {
  final String studentCode;
  final String studentName;
  final String? status; // null = todavía sin registro
  final DateTime? markedAt;

  const RosterEntry({
    required this.studentCode,
    required this.studentName,
    required this.status,
    required this.markedAt,
  });

  bool get hasRecord => status != null;

  String get statusLabel {
    if (status == 'present') return 'Presente';
    if (status == 'late') return 'Tarde';
    return 'Ausente';
  }
}
