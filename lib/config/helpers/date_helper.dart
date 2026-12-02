class DateHelper {
  static const _dayNames = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  static const _monthNames = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  static String todayText(DateTime now) {
    return '${_dayNames[now.weekday - 1]}, ${now.day} de ${_monthNames[now.month - 1]}';
  }

  // 'viernes 4 de diciembre'
  static String longDate(DateTime date) {
    return '${_dayNames[date.weekday - 1]} ${date.day} de ${_monthNames[date.month - 1]}';
  }

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Buenos días';
    if (now.hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  static const _shortMonthNames = [
    'ENE',
    'FEB',
    'MAR',
    'ABR',
    'MAY',
    'JUN',
    'JUL',
    'AGO',
    'SEP',
    'OCT',
    'NOV',
    'DIC',
  ];

  // 'OCT'
  static String shortMonth(DateTime date) => _shortMonthNames[date.month - 1];

  // '10:03 a. m.'
  static String timeText(DateTime time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'p. m.' : 'a. m.';
    return '$hour12:$minute $period';
  }
}
