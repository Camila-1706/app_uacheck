import 'class_time.dart';

class Course {
  final String id;
  final String teacherId;
  final String name;
  final String code;
  final String groupName;
  final String classroom;
  final List<ClassTime> schedule; // un horario por cada día de clase
  final int shownDay; // día cuyo horario muestran startTime y endTime
  final int studentsCount;
  final String teacherName; // solo llega cuando consulta el estudiante

  const Course({
    required this.id,
    required this.teacherId,
    required this.name,
    required this.code,
    required this.groupName,
    required this.classroom,
    required this.schedule,
    this.shownDay = 0,
    required this.studentsCount,
    this.teacherName = '',
  });

  static const _dayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  String get title => '$name - $groupName';

  List<int> get days => schedule.map((classTime) => classTime.day).toList();

  // Horario del día que se está mostrando (si no hay, el primero)
  ClassTime get _shownTime {
    for (final classTime in schedule) {
      if (classTime.day == shownDay) return classTime;
    }
    return schedule.isEmpty
        ? const ClassTime(day: 0, startTime: '00:00', endTime: '00:00')
        : schedule.first;
  }

  String get startTime => _shownTime.startTime;
  String get endTime => _shownTime.endTime;

  // Copia de la materia que muestra el horario de ese día
  Course onDay(int weekday) => Course(
    id: id,
    teacherId: teacherId,
    name: name,
    code: code,
    groupName: groupName,
    classroom: classroom,
    schedule: schedule,
    shownDay: weekday,
    studentsCount: studentsCount,
    teacherName: teacherName,
  );

  // 'Lun/Mié 08:00' si todos los días tienen la misma hora;
  // si no, 'Mié 14:00, Vie 09:00'
  String get scheduleText {
    final sameStartTime = schedule.every(
      (classTime) => classTime.startTime == schedule.first.startTime,
    );

    if (sameStartTime) {
      final names = days.map((day) => _dayNames[day - 1]).join('/');
      return '$names $startTime';
    }

    return schedule
        .map(
          (classTime) =>
              '${_dayNames[classTime.day - 1]} ${classTime.startTime}',
        )
        .join(', ');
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
        .map((course) => course.onDay(now.weekday))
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
