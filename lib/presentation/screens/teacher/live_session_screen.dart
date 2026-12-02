import 'dart:async';

import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/helpers/qr_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/roster_entry.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_attendance_student.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../widgets/shared/scanner_error_view.dart';

class LiveSessionScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const LiveSessionScreen({super.key, required this.sessionId});

  @override
  ConsumerState<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends ConsumerState<LiveSessionScreen> {
  static const _refreshSeconds = 5;
  static const _defaultHint =
      'Centra el código QR del estudiante dentro del marco';

  final _scannerController = MobileScannerController(
    formats: [BarcodeFormat.qrCode],
  );

  Timer? _timer;
  bool _processing =
      false; // true mientras se muestra un resultado: ignora lecturas
  bool _hasError = false;
  bool _ending = false;
  String? _lastToken; // evita procesar dos veces el mismo QR
  String _hintText = _defaultHint;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: _refreshSeconds),
      (_) => ref.invalidate(sessionRosterProvider(widget.sessionId)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scannerController.dispose();
    super.dispose();
  }

  // Muestra un mensaje 2.5 segundos y luego deja volver a escanear
  Future<void> _showFeedback(String message, {required bool isError}) async {
    if (!mounted) return;
    setState(() {
      _processing = true;
      _hasError = isError;
      _hintText = message;
    });

    await Future.delayed(const Duration(milliseconds: 2500));
    if (!mounted) return;
    setState(() {
      _processing = false;
      _hasError = false;
      _hintText = _defaultHint;
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;

    final rawText = capture.barcodes.isEmpty
        ? null
        : capture.barcodes.first.rawValue;
    if (rawText == null) return;

    final studentToken = QrHelper.parseStudentQr(rawText);
    if (studentToken == null) {
      _showFeedback('Ese código no es un carné de UACheck.', isError: true);
      return;
    }
    if (studentToken == _lastToken) return;

    _lastToken = studentToken;
    setState(() => _processing = true);

    try {
      final result = await ref
          .read(sessionRepositoryProvider)
          .markAttendanceByTeacherScan(
            sessionId: widget.sessionId,
            token: studentToken,
          );

      ref.invalidate(sessionRosterProvider(widget.sessionId));
      final statusText = result.isLate ? 'Tarde' : 'Presente';
      _showFeedback('${result.studentName}: $statusText', isError: false);
    } catch (e) {
      _lastToken = null; // permite reintentar si falló
      _showFeedback(AppException.messageOf(e), isError: true);
    }
  }

  Future<void> _showStatusSheet(RosterEntry entry) async {
    final chosenStatus = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                entry.studentName.isEmpty
                    ? entry.studentCode
                    : entry.studentName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            ListTile(
              leading: Icon(
                Icons.check_circle_outline,
                color: AppColors.primary,
              ),
              title: const Text('Presente'),
              onTap: () => Navigator.of(sheetContext).pop('present'),
            ),
            ListTile(
              leading: const Icon(Icons.access_time, color: AppColors.warning),
              title: const Text('Tarde'),
              onTap: () => Navigator.of(sheetContext).pop('late'),
            ),
            ListTile(
              leading: const Icon(
                Icons.cancel_outlined,
                color: AppColors.danger,
              ),
              title: const Text('Ausente'),
              onTap: () => Navigator.of(sheetContext).pop('absent'),
            ),
          ],
        ),
      ),
    );

    if (chosenStatus == null || !mounted) return;

    try {
      await ref
          .read(sessionRepositoryProvider)
          .setAttendanceManually(
            sessionId: widget.sessionId,
            studentCode: entry.studentCode,
            status: chosenStatus,
          );
      ref.invalidate(sessionRosterProvider(widget.sessionId));
      if (mounted) context.showMessage('Asistencia actualizada');
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    }
  }

  Future<void> _endSession() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Finalizar sesión'),
        content: const Text(
          'Los estudiantes que no hayan marcado quedarán como ausentes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Finalizar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _ending = true);

    try {
      await ref.read(sessionRepositoryProvider).endSession(widget.sessionId);
      _timer?.cancel();
      if (!mounted) return;

      context.showMessage('Sesión finalizada');
      context.go('/teacher/home');
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _ending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(sessionProvider(widget.sessionId));
    final rosterAsync = ref.watch(sessionRosterProvider(widget.sessionId));

    final courseTitle = sessionAsync.maybeWhen(
      data: (session) => session.courseTitle,
      orElse: () => 'Sesión en vivo',
    );

    return Scaffold(
      appBar: const CustomAppBar(title: 'Sesión en vivo', showBackButton: true),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: 300,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MobileScanner(
                        controller: _scannerController,
                        onDetect: _onDetect,
                        errorBuilder: (context, error) =>
                            ScannerErrorView(error: error),
                      ),
                    ),
                    Positioned(
                      top: 16,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _hasError
                                    ? AppColors.danger
                                    : AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'CÁMARA ACTIVA',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: TextButton.icon(
                        onPressed: () => context.pushReplacement(
                          '/teacher/session/${widget.sessionId}/qr',
                        ),
                        icon: const Icon(
                          Icons.qr_code_2,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: const Text(
                          'Mostrar QR',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 16,
                      left: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _hintText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _hasError ? Colors.redAccent : Colors.white,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: rosterAsync.when(
                  skipLoadingOnReload: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Text(
                    AppException.messageOf(error),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  data: (roster) => _buildRoster(courseTitle, roster),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 24.0),
          child: CustomButton(
            text: 'Finalizar sesión',
            icon: Icons.crop_square,
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
            isLoading: _ending,
            onPressed: _ending ? null : _endSession,
          ),
        ),
      ),
    );
  }

  Widget _buildRoster(String courseTitle, List<RosterEntry> roster) {
    var markedCount = 0;
    for (final entry in roster) {
      if (entry.status == 'present' || entry.status == 'late') markedCount++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomSectionHeader(
          title: courseTitle,
          subtitle: 'Toca un estudiante para marcarlo o corregirlo',
          badgeText: '$markedCount / ${roster.length}',
        ),
        const SizedBox(height: 16),
        if (roster.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Esta materia aún no tiene estudiantes matriculados.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        else
          for (final entry in roster)
            InkWell(
              onTap: () => _showStatusSheet(entry),
              child: AttendanceStudent(
                letter: entry.studentName.isEmpty
                    ? '?'
                    : entry.studentName[0].toUpperCase(),
                name: entry.studentName.isEmpty
                    ? entry.studentCode
                    : entry.studentName,
                subtitle: entry.markedAt == null
                    ? '${entry.studentCode} · sin registro'
                    : '${entry.studentCode} · ${DateHelper.timeText(entry.markedAt!)}',
                estado: entry.statusLabel,
              ),
            ),
        const SizedBox(height: 16),
      ],
    );
  }
}
