import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/course_report.dart';
import 'app_exception.dart';
import 'date_helper.dart';

class ReportExporter {
  static const _xlsxMimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  // Abre el menú de compartir con el archivo ya generado
  static Future<void> share({
    required CourseReport report,
    required bool asExcel,
  }) async {
    final rows = buildRows(report);
    final fileBytes = asExcel ? _toXlsxBytes(rows) : _toCsvBytes(rows);
    final extension = asExcel ? 'xlsx' : 'csv';
    final mimeType = asExcel ? _xlsxMimeType : 'text/csv';
    final fileName = 'asistencia_${_safeName(report.courseTitle)}.$extension';

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(fileBytes, mimeType: mimeType)],
        fileNameOverrides: [fileName],
        text: 'Reporte de asistencia - ${report.courseTitle}',
      ),
    );
  }

  // La tabla completa como filas de texto (sirve para CSV y Excel)
  static List<List<String>> buildRows(CourseReport report) {
    final rows = <List<String>>[];

    rows.add(['Reporte de asistencia']);
    rows.add([report.courseTitle]);
    rows.add([
      'Generado el ${DateHelper.todayText(DateTime.now())}',
      'P = Presente',
      'T = Tarde',
      'A = Ausente',
    ]);

    final headerRow = ['Código', 'Estudiante'];
    for (final date in report.sessionDates) {
      headerRow.add(_dateLabel(date));
    }
    headerRow.addAll(['Presentes', 'Tardes', 'Ausencias', '% Asistencia']);
    rows.add(headerRow);

    for (final student in report.students) {
      final studentRow = [student.code, student.name];
      for (final status in student.statuses) {
        studentRow.add(_statusLetter(status));
      }
      studentRow.addAll([
        '${student.presentCount}',
        '${student.lateCount}',
        '${student.absentCount}',
        '${student.attendancePercentage}%',
      ]);
      rows.add(studentRow);
    }

    return rows;
  }

  static Uint8List _toCsvBytes(List<List<String>> rows) {
    final lines = <String>[];
    for (final row in rows) {
      lines.add(row.map(_csvCell).join(';'));
    }

    // El BOM (0xEF, 0xBB, 0xBF) hace que Excel lea bien las tildes y la ñ
    return Uint8List.fromList([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode(lines.join('\r\n')),
    ]);
  }

  static String _csvCell(String value) {
    final needsQuotes =
        value.contains(';') || value.contains('"') || value.contains('\n');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static Uint8List _toXlsxBytes(List<List<String>> rows) {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Asistencia');
    final sheet = excel['Asistencia'];

    for (final row in rows) {
      sheet.appendRow(row.map((value) => TextCellValue(value)).toList());
    }

    final bytes = excel.save();
    if (bytes == null) {
      throw const AppException('No se pudo generar el archivo de Excel.');
    }
    return Uint8List.fromList(bytes);
  }

  static String _dateLabel(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  static String _statusLetter(String status) {
    if (status == 'present') return 'P';
    if (status == 'late') return 'T';
    return 'A';
  }

  static String _safeName(String text) {
    const withAccent = 'áéíóúüñÁÉÍÓÚÜÑ';
    const withoutAccent = 'aeiouunAEIOUUN';

    var result = text;
    for (var i = 0; i < withAccent.length; i++) {
      result = result.replaceAll(withAccent[i], withoutAccent[i]);
    }
    return result.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  }
}
