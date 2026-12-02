import '../../domain/entities/class_time.dart';
import '../../domain/entities/course.dart';
import '../models/course_model.dart';

class CourseMapper {
  static Course toEntity(CourseModel m) => Course(
    id: m.id,
    teacherId: m.teacherId,
    name: m.name,
    code: m.code,
    groupName: m.groupName,
    classroom: m.classroom,
    schedule: _toSchedule(m),
    studentsCount: m.studentsCount,
    teacherName: m.teacherName,
  );

  // Junta las tres listas (días, inicios y fines) en un horario por día
  static List<ClassTime> _toSchedule(CourseModel m) {
    final schedule = <ClassTime>[];
    for (var i = 0; i < m.days.length; i++) {
      schedule.add(
        ClassTime(
          day: m.days[i],
          startTime: _hhmm(m.startTimes[i]),
          endTime: _hhmm(m.endTimes[i]),
        ),
      );
    }
    return schedule;
  }

  static String _hhmm(String time) {
    return time.length >= 5 ? time.substring(0, 5) : time;
  }
}
