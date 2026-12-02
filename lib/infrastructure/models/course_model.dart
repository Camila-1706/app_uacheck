class CourseModel {
  final String id;
  final String teacherId;
  final String name;
  final String code;
  final String groupName;
  final String classroom;
  final List<int> days;
  final List<String> startTimes;
  final List<String> endTimes;
  final int studentsCount;
  final String teacherName;

  const CourseModel({
    required this.id,
    required this.teacherId,
    required this.name,
    required this.code,
    required this.groupName,
    required this.classroom,
    required this.days,
    required this.startTimes,
    required this.endTimes,
    required this.studentsCount,
    this.teacherName = '',
  });

  factory CourseModel.fromMap(Map<String, dynamic> map) {
    // Cuando pedimos 'enrollments(count)', Supabase responde: [{count: 3}]
    int count = 0;
    final enrollments = map['enrollments'];
    if (enrollments is List && enrollments.isNotEmpty) {
      count = enrollments.first['count'] as int;
    }
    // El docente llega como {full_name: ...} solo en la consulta del estudiante
    final teacher = map['users'];
    final teacherName = teacher is Map
        ? (teacher['full_name'] as String? ?? '')
        : '';

    return CourseModel(
      id: map['id'] as String,
      teacherId: map['teacher_id'] as String,
      name: map['name'] as String,
      code: map['code'] as String? ?? '',
      groupName: map['group_name'] as String,
      classroom: map['classroom'] as String? ?? '',
      days: List<int>.from(map['days'] as List),
      startTimes: List<String>.from(map['start_times'] as List),
      endTimes: List<String>.from(map['end_times'] as List),
      studentsCount: count,
      teacherName: teacherName,
    );
  }
}
