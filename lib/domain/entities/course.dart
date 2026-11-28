class Course {
  final String id;
  final String teacherId;
  final String name;
  final String code;
  final String groupName;
  final String classroom;
  final List<int> days;
  final String startTime;
  final String endTime;
  final int studentsCount;
  final String teacherName; // solo llega cuando consulta el estudiante

  const Course({
    required this.id,
    required this.teacherId,
    required this.name,
    required this.code,
    required this.groupName,
    required this.classroom,
    required this.days,
    required this.startTime,
    required this.endTime,
    required this.studentsCount,
    this.teacherName = '',
  });

  static const _dayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  String get title => '$name - $groupName';

  String get scheduleText {
    final names = days.map((d) => _dayNames[d - 1]).join('/');
    return '$names $startTime';
  }

  // weekday de DateTime: lunes es 1 y domingo es 7 (igual que guardamos days)
  bool isOnDay(int weekday) => days.contains(weekday);

  bool isInProgress(DateTime now) {
    final currentMinutes = now.hour * 60 + now.minute;
    return currentMinutes >= _toMinutes(startTime) &&
        currentMinutes < _toMinutes(endTime);
  }

  // para ScheduleTitle
  String get startPeriod {
    final startHour = int.parse(startTime.split(':')[0]);
    return startHour >= 12 ? 'P.M' : 'A.M';
  }

  int minutesUntilStart(DateTime now) {
    final currentMinutes = now.hour * 60 + now.minute;
    return _toMinutes(startTime) - currentMinutes;
  }

  // Materias que se dictan hoy, ordenadas por hora de inicio
  static List<Course> forToday(List<Course> courses, DateTime now) {
    final todayCourses = courses
        .where((course) => course.isOnDay(now.weekday))
        .toList();
    todayCourses.sort((a, b) => a.startTime.compareTo(b.startTime));
    return todayCourses;
  }

  // La clase en curso; si no hay, la próxima de hoy; si no, null
  static Course? currentOrNext(List<Course> todayCourses, DateTime now) {
    for (final course in todayCourses) {
      if (course.isInProgress(now)) return course;
    }
    for (final course in todayCourses) {
      if (course.isUpcoming(now)) return course;
    }
    return null;
  }

  bool isUpcoming(DateTime now) {
    final currentMinutes = now.hour * 60 + now.minute;
    return _toMinutes(startTime) > currentMinutes;
  }

  // '10:30' es = 630
  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }
}
