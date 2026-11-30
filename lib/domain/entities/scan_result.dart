class ScanResult {
  final String studentName;
  final String status;

  const ScanResult({required this.studentName, required this.status});

  bool get isLate => status == 'late';
}
