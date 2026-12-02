import 'dart:async';

import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/qr_helper.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../widgets/shared/user_photo.dart';

class StudentCardScreen extends ConsumerStatefulWidget {
  const StudentCardScreen({super.key});

  @override
  ConsumerState<StudentCardScreen> createState() => _StudentCardScreenState();
}

class _StudentCardScreenState extends ConsumerState<StudentCardScreen> {
  static const _rotationSeconds = 30; // cada cuánto cambia el QR

  Timer? _timer;
  String? _qrData;
  String? _errorMessage;
  int _secondsLeft = _rotationSeconds;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _refreshToken();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (_secondsLeft <= 1) {
      _refreshToken();
    } else {
      setState(() => _secondsLeft--);
    }
  }

  // Pide un token nuevo al servidor y arma el QR con él
  Future<void> _refreshToken() async {
    if (_refreshing) return;
    _refreshing = true;

    try {
      final token = await ref
          .read(sessionRepositoryProvider)
          .createStudentQrToken();
      if (!mounted) return;

      setState(() {
        _qrData = QrHelper.buildStudentQr(token);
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
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Mi carné digital',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  // La foto le sirve al docente para confirmar quién muestra el QR
                  UserPhoto(photoUrl: user.photoUrl, radius: 44),
                  const SizedBox(height: 12),
                  Text(
                    user.fullName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Código ${user.code}',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  Text(
                    user.program,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    height: 240,
                    width: 240,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _qrData == null
                        ? const Center(child: CircularProgressIndicator())
                        : QrImageView(data: _qrData!),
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
                  Text(
                    'Se actualiza en $_secondsLeft s',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text(
                    'Muéstrale este código a tu docente. Cambia cada 30 segundos y solo sirve una vez.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
