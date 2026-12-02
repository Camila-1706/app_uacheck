// Horario de un día de clase. day: 1 = lunes ... 7 = domingo
class ClassTime {
  final int day;
  final String startTime; // '14:00'
  final String endTime; // '16:00'

  const ClassTime({
    required this.day,
    required this.startTime,
    required this.endTime,
  });
}
