import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  final String email;

  const VerifyEmailScreen({super.key, required this.email});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _resending = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final success = await ref
        .read(authProvider.notifier)
        .verifyRegistrationCode(
          email: widget.email,
          code: _codeController.text,
        );

    // Si salió bien no hay que navegar: el router lo lleva a su inicio
    if (!success && mounted) {
      final errorMessage =
          ref.read(authProvider).error ?? 'No se pudo verificar el código';
      context.showMessage(errorMessage, error: true);
    }
  }

  Future<void> _resendCode() async {
    setState(() => _resending = true);
    try {
      await ref
          .read(authProvider.notifier)
          .resendRegistrationCode(widget.email);
      if (mounted) context.showMessage('Te enviamos un código nuevo.');
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  String? _validateCode(String? value) {
    if (value == null || !RegExp(r'^[0-9]{6,10}$').hasMatch(value.trim())) {
      return 'Escribe el código de tu correo';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authProvider).loading;

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Verificar correo',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enviamos un código a ${widget.email}. '
                    'Escríbelo para activar tu cuenta.',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _codeController,
                    label: 'Código',
                    hintText: 'Código del correo',
                    prefixIcon: Icons.pin_outlined,
                    keyboardType: TextInputType.number,
                    validator: _validateCode,
                  ),
                  const SizedBox(height: 20),
                  CustomButton(
                    text: 'Verificar y entrar',
                    isLoading: isLoading,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    onPressed: isLoading ? null : _verifyCode,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: (isLoading || _resending) ? null : _resendCode,
                      child: const Text('Reenviar código'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Si no te llega, revisa spam. Si ya tenías una cuenta con este '
                    'correo, inicia sesión o recupera tu contraseña.',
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
