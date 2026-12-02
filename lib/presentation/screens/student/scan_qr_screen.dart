import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/location_helper.dart';
import 'package:app_uacheck_1/config/helpers/qr_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/domain/entities/course.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_bottom_navigation.dart';
import 'package:flutter/material.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/scanner_error_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../config/helpers/bluetooth_helper.dart';

class ScanQrScreen extends ConsumerStatefulWidget {
  const ScanQrScreen({super.key});

  @override
  ConsumerState<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends ConsumerState<ScanQrScreen> {
  static const _defaultStatus = 'Apunta la cámara al código QR del docente';

  final _scannerController = MobileScannerController(
    formats: [BarcodeFormat.qrCode],
  );

  bool _isFlashOn = false;
  bool _processing =
      false; // true mientras se valida un QR: ignora otras lecturas
  bool _hasError = false;
  String _statusText = 'Obteniendo ubicación...';

  @override
  void initState() {
    super.initState();
    _prepareLocation();
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  // Pide el permiso y calienta el GPS desde que se abre la pantalla
  Future<void> _prepareLocation() async {
    try {
      await LocationHelper.getCurrentPosition();
      if (!mounted) return;
      setState(() => _statusText = _defaultStatus);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusText = AppException.messageOf(e);
        _hasError = true;
      });
    }
  }

  Future<void> _toggleFlash() async {
    try {
      await _scannerController.toggleTorch();
      setState(() => _isFlashOn = !_isFlashOn);
    } catch (_) {
      // algunos celulares no tienen linterna
    }
  }

  // Muestra un error 3 segundos y luego deja volver a escanear
  Future<void> _showTemporaryError(String message) async {
    if (!mounted) return;
    setState(() {
      _processing = true;
      _hasError = true;
      _statusText = message;
    });

    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    setState(() {
      _processing = false;
      _hasError = false;
      _statusText = _defaultStatus;
    });
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;

    final rawText = capture.barcodes.isEmpty
        ? null
        : capture.barcodes.first.rawValue;
    if (rawText == null) return;

    // 1. ¿Es un QR de UACheck?
    final qrData = QrHelper.parseSessionQr(rawText);
    if (qrData == null) {
      _showTemporaryError('Ese código no es de UACheck.');
      return;
    }

    setState(() {
      _processing = true;
      _hasError = false;
      _statusText = 'Validando tu ubicación...';
    });

    try {
      // 2. Ubicación actual del estudiante
      final position = await LocationHelper.getCurrentPosition();
      if (!mounted) return;
      // 3. Si el docente emite Bluetooth, se busca su señal
      String? bluetoothCode;
      if (qrData.usesBluetooth) {
        setState(() => _statusText = 'Buscando el Bluetooth del docente...');
        bluetoothCode = await BluetoothHelper.findTeacherCode(qrData.sessionId);
        if (!mounted) return;
      }
      setState(() => _statusText = 'Registrando asistencia...');

      // 4. El servidor valida todo y devuelve 'present' o 'late'
      final status = await ref
          .read(sessionRepositoryProvider)
          .markAttendanceByQr(
            sessionId: qrData.sessionId,
            token: qrData.token,
            latitude: position.latitude,
            longitude: position.longitude,
            bluetoothCode: bluetoothCode,
          );
      if (!mounted) return;

      ref.invalidate(studentAttendanceProvider);
      ref.invalidate(studentHistoryProvider);

      await _showSuccessDialog(status);
      if (mounted) context.go('/student/home');
    } catch (e) {
      _showTemporaryError(AppException.messageOf(e));
    }
  }

  Future<void> _showSuccessDialog(String status) {
    final isLate = status == 'late';

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          isLate ? Icons.watch_later_outlined : Icons.check_circle,
          color: isLate ? AppColors.warning : AppColors.success,
          size: 48,
        ),
        title: Text(
          isLate ? 'Asistencia registrada (tarde)' : '¡Asistencia registrada!',
          textAlign: TextAlign.center,
        ),
        content: Text(
          isLate
              ? 'Llegaste después de la tolerancia, quedaste como Tarde.'
              : 'Quedaste como Presente en esta clase.',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // La clase actual o próxima de hoy, para mostrar arriba
    final todayCourse = ref
        .watch(studentCoursesProvider)
        .maybeWhen<Course?>(
          data: (courses) =>
              Course.currentOrNext(Course.forToday(courses, now), now),
          orElse: () => null,
        );

    return Scaffold(
      appBar: const CustomAppBar(title: 'Clases', showBackButton: true),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                if (todayCourse != null) ...[
                  _buildCourseCard(todayCourse, now),
                  const SizedBox(height: 16),
                ],

                Container(
                  height: 360,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF26332D),
                    borderRadius: BorderRadius.circular(18),
                  ),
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
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Stack(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          color: _hasError
                                              ? Colors.redAccent
                                              : Colors.greenAccent,
                                          size: 10,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _statusText,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: _toggleFlash,
                                  icon: Icon(
                                    _isFlashOn
                                        ? Icons.flash_on
                                        : Icons.flash_off,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.black.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Center(
                              child: Container(
                                width: 210,
                                height: 210,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.greenAccent,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                InkWell(
                  onTap: () => context.push('/student/card'),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 14.0,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8.0),
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.badge_outlined,
                            color: Theme.of(context).colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Mostrar mi carné digital',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const CustomBottomNavigation(indexActual: 1),
    );
  }

  Widget _buildCourseCard(Course course, DateTime now) {
    final badgeText = course.isInProgress(now) ? 'En curso' : 'Próxima';

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.watch_later_outlined,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${course.startTime} - ${course.endTime}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  course.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.meeting_room_outlined,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Aula ${course.classroom}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    if (course.teacherName.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Icon(
                        Icons.person_outline,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Prof. ${course.teacherName}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.background,
            child: Icon(
              Icons.laptop_mac,
              color: Theme.of(context).colorScheme.onSurface,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}
