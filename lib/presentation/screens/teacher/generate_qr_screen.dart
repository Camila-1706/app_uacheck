import 'dart:async';

import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/date_helper.dart';
import 'package:app_uacheck_1/config/helpers/qr_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/attendance_session.dart';
import 'package:app_uacheck_1/domain/entities/roster_entry.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_attendance_student.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../config/helpers/bluetooth_helper.dart';
import '../../widgets/teacher/attendance_status_sheet.dart';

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
  String? _qrToken;
  bool? _bluetoothActive; // null mientras se revisa el Bluetooth
  String? _errorMessage;
  int _secondsLeft = _rotationSeconds;
  int _secondsSinceRefresh = 0;
  bool _rotating = false;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    _rotateToken();
    _startBluetooth();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    BluetoothHelper.stopBroadcast();
    super.dispose();
  }

  // Texto del QR; lleva una marca cuando el Bluetooth está activo
  String? get _qrData {
    // Espera a saber si hay Bluetooth, para no mostrar un QR sin la marca B
    if (_qrToken == null || _bluetoothActive == null) return null;
    return QrHelper.buildSessionQr(
      widget.sessionId,
      _qrToken!,
      usesBluetooth: _bluetoothActive == true,
    );
  }

  // Emite la señal Bluetooth de la sesión. Si el celular no puede,
  // la sesión sigue funcionando solo con QR y GPS.
  Future<void> _startBluetooth() async {
    final sessionRepository = ref.read(sessionRepositoryProvider);
    var bluetoothActive = false;

    try {
      if (await BluetoothHelper.canBroadcast()) {
        final bluetoothCode = await sessionRepository.setSessionBluetooth(
          widget.sessionId,
          enabled: true,
        );
        bluetoothActive = await BluetoothHelper.startBroadcast(
          widget.sessionId,
          bluetoothCode!,
        );
      }

      // Si no se pudo emitir, se apaga en el servidor para no bloquear a los estudiantes
      if (!bluetoothActive) {
        await sessionRepository.setSessionBluetooth(
          widget.sessionId,
          enabled: false,
        );
      }
    } catch (e) {
      debugPrint('Error activando Bluetooth: $e');
    }

    if (mounted) setState(() => _bluetoothActive = bluetoothActive);
  }

  // Se ejecuta cada segundo
  void _onTick() {
    _secondsSinceRefresh++;
    if (_secondsSinceRefresh >= _refreshRecordsSeconds) {
      _secondsSinceRefresh = 0;
      ref.invalidate(sessionRosterProvider(widget.sessionId));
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
        _qrToken = token;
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

  // Al salir con la flecha de atrás: avisa que la sesión sigue abierta
  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Salir sin finalizar?'),
        content: const Text(
          'La sesión seguirá abierta y no contará en las estadísticas hasta que la finalices. '
          'Puedes volver a ella iniciando la asistencia de esta materia otra vez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Salir'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Quedarme'),
          ),
        ],
      ),
    );

    if (leave == true && mounted && context.canPop()) context.pop();
  }

  Widget _buildBluetoothStatus() {
    final String statusText;
    final Color statusColor;

    if (_bluetoothActive == null) {
      statusText = 'Activando Bluetooth...';
      statusColor = AppColors.textMuted;
    } else if (_bluetoothActive!) {
      statusText = 'Bluetooth activo: deja esta pantalla abierta';
      statusColor = AppColors.success;
    } else {
      statusText = 'Sin Bluetooth: la asistencia se valida solo con QR y GPS';
      statusColor = AppColors.warning;
    }

    return Row(
      children: [
        Icon(Icons.bluetooth, size: 16, color: statusColor),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            statusText,
            style: TextStyle(color: statusColor, fontSize: 12),
          ),
        ),
      ],
    );
  }

  // Lista de todos los matriculados; al tocar uno se puede cambiar su estado
  Widget _buildRoster(String headerSubtitle, List<RosterEntry> roster) {
    var markedCount = 0;
    for (final entry in roster) {
      if (entry.status == 'present' || entry.status == 'late') markedCount++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomSectionHeader(
          title: 'Registros',
          subtitle: headerSubtitle,
          badgeText: '$markedCount/${roster.length}',
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text(
            'Toca un estudiante para marcarlo o corregirlo',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 12),
        if (roster.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: Text(
                'Esta materia aún no tiene estudiantes matriculados.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          )
        else
          for (final entry in roster)
            InkWell(
              onTap: () => AttendanceStatusSheet.show(
                context,
                ref,
                sessionId: widget.sessionId,
                entry: entry,
              ),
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(sessionProvider(widget.sessionId));
    final rosterAsync = ref.watch(sessionRosterProvider(widget.sessionId));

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

    // canPop: false = el botón atrás del celular no sale directo, primero pregunta
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: CustomAppBar(
          title: 'Generar QR',
          showBackButton: true,
          onBackTap: _confirmExit,
        ),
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
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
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
                  const SizedBox(height: 8),
                  _buildBluetoothStatus(),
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

                  // skipLoadingOnReload: al recargar cada 5 s se conserva la lista
                  // en vez de mostrar un spinner
                  rosterAsync.when(
                    skipLoadingOnReload: true,
                    loading: () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => Text(
                      AppException.messageOf(error),
                      style: const TextStyle(color: AppColors.danger),
                    ),
                    data: (roster) => _buildRoster(headerSubtitle, roster),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 8.0,
              horizontal: 24.0,
            ),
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
      ),
    );
  }
}
