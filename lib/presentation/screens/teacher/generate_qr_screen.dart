import 'dart:async';

import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/helpers/qr_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/attendance_session.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_attendance_student.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

class GenerateQrScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const GenerateQrScreen({super.key, required this.sessionId});

  @override
  ConsumerState<GenerateQrScreen> createState() => _GenerateQrScreenState();
}

class _GenerateQrScreenState extends ConsumerState<GenerateQrScreen> {
  static const _rotationSeconds = 20; // cada cuánto cambia el QR
  static const _refreshRecordsSeconds = 5; // cada cuánto se recarga la lista

  Timer? _timer;
  String? _qrData;
  String? _errorMessage;
  int _secondsLeft = _rotationSeconds;
  int _secondsSinceRefresh = 0;
  bool _rotating = false;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    _rotateToken();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Se ejecuta cada segundo
  void _onTick() {
    _secondsSinceRefresh++;
    if (_secondsSinceRefresh >= _refreshRecordsSeconds) {
      _secondsSinceRefresh = 0;
      ref.invalidate(sessionRecordsProvider(widget.sessionId));
    }

    if (_secondsLeft <= 1) {
      _rotateToken();
    } else {
      setState(() => _secondsLeft--);
    }
  }

  // Pide un token nuevo al servidor y arma el QR con él
  Future<void> _rotateToken() async {
    if (_rotating) return; // ya hay una petición en curso
    _rotating = true;

    try {
      final token = await ref
          .read(sessionRepositoryProvider)
          .rotateToken(widget.sessionId);
      if (!mounted) return;

      setState(() {
        _qrData = QrHelper.buildSessionQr(widget.sessionId, token);
        _secondsLeft = _rotationSeconds;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppException.messageOf(e);
        _secondsLeft = 5; // reintenta en 5 segundos
      });
    } finally {
      _rotating = false;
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
    final recordsAsync = ref.watch(sessionRecordsProvider(widget.sessionId));

    final session = sessionAsync.maybeWhen<AttendanceSession?>(
      data: (value) => value,
      orElse: () => null,
    );

    String headerSubtitle = '';
    if (session != null) {
      headerSubtitle = session.lateAfterMinutes == 0
          ? '${session.courseTitle} · sin estado "tarde"'
          : '${session.courseTitle} · tarde después de ${session.lateAfterMinutes} min';
    }

    return Scaffold(
      appBar: const CustomAppBar(title: 'Generar QR', showBackButton: true),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.successSoft,
                          child: Icon(
                            Icons.timer_outlined,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ciclo de validez',
                              style: TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '00:${_secondsLeft.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: _rotateToken,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text(
                        'Regenerar',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.background,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onSurface,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _secondsLeft / _rotationSeconds,
                    backgroundColor: AppColors.border,
                    color: Theme.of(context).colorScheme.primary,
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 12),

                Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white,
                      border: Border.all(color: AppColors.border),
                    ),
                    height: 240,
                    width: 240,
                    padding: const EdgeInsets.all(16),
                    child: _qrData == null
                        ? const Center(child: CircularProgressIndicator())
                        : QrImageView(data: _qrData!),
                  ),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                CustomSectionHeader(
                  title: 'Registros',
                  subtitle: headerSubtitle,
                  badgeText:
                      '${recordsAsync.maybeWhen(data: (list) => list.length, orElse: () => 0)}/${session?.totalStudents ?? 0}',
                ),
                const SizedBox(height: 12),

                // skipLoadingOnReload: al recargar cada 5 s se conserva la lista
                // en vez de mostrar un spinner
                recordsAsync.when(
                  skipLoadingOnReload: true,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Text(
                    AppException.messageOf(error),
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  data: (records) {
                    if (records.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            'Aún nadie ha marcado asistencia.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final record in records)
                          AttendanceStudent(
                            letter: record.studentName.isEmpty
                                ? '?'
                                : record.studentName[0].toUpperCase(),
                            name: record.studentName,
                            subtitle:
                                '${record.studentCode} · ${DateHelper.timeText(record.markedAt)}',
                            estado: record.statusLabel,
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 24.0),
          child: CustomButton(
            icon: Icons.rectangle_outlined,
            text: 'Finalizar sesión',
            backgroundColor: AppColors.danger,
            foregroundColor: Colors.white,
            isLoading: _ending,
            onPressed: _ending ? null : _endSession,
          ),
        ),
      ),
    );
  }
}
