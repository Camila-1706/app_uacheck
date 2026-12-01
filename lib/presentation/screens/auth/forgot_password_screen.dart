import 'package:app_uacheck_1/config/constants/app_constants.dart';
import 'package:app_uacheck_1/config/helpers/app_exception.dart';
import 'package:app_uacheck_1/config/helpers/context_extensions.dart';
import 'package:app_uacheck_1/config/helpers/validators.dart';
import 'package:app_uacheck_1/config/theme/app_colors.dart';
import 'package:app_uacheck_1/presentation/providers/providers.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_app_bar.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_button.dart';
import 'package:app_uacheck_1/presentation/widgets/shared/custom_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _codeSent = false; // false = paso 1 (correo), true = paso 2 (código)
  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // Sirve para enviar y para reenviar el código
  Future<void> _sendCode() async {
    // En el paso 2 ya no existe el formulario del correo, por eso el "?"
    final emailIsValid =
        _codeSent || (_emailFormKey.currentState?.validate() ?? false);
    if (!emailIsValid) return;

    setState(() => _loading = true);

    try {
      await ref
          .read(authProvider.notifier)
          .resetPassword(_emailController.text);
      if (!mounted) return;

      setState(() => _codeSent = true);
      context.showMessage(
        'Si el correo está registrado, te enviamos un código.',
      );
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_resetFormKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await ref
          .read(authProvider.notifier)
          .resetPasswordWithCode(
            email: _emailController.text,
            code: _codeController.text,
            newPassword: _newPasswordController.text,
          );
      if (!mounted) return;

      context.showMessage('Contraseña actualizada. Ya puedes iniciar sesión.');
      context.pop(); // vuelve al login
    } catch (e) {
      if (mounted) context.showMessage(AppException.messageOf(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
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
    return Scaffold(
      appBar: const CustomAppBar(
        title: 'Recuperar contraseña',
        showBackButton: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: _codeSent ? _buildResetStep() : _buildEmailStep(),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailStep() {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Escribe tu correo institucional y te enviaremos un código para cambiar tu contraseña.',
            style: TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _emailController,
            label: 'Correo institucional',
            hintText: 'nombre${AppConstants.institutionalDomain}',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.institutionalEmail,
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: 'Enviar código',
            isLoading: _loading,
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            onPressed: _loading ? null : _sendCode,
          ),
        ],
      ),
    );
  }

  Widget _buildResetStep() {
    return Form(
      key: _resetFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enviamos un código a ${_emailController.text.trim()}. '
            'Escríbelo junto con tu nueva contraseña.',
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
          const SizedBox(height: 14),
          _buildPasswordField(
            controller: _newPasswordController,
            label: 'Nueva contraseña',
            validator: Validators.newPassword,
          ),
          const SizedBox(height: 14),
          _buildPasswordField(
            controller: _confirmPasswordController,
            label: 'Confirmar contraseña',
            validator: (value) => value == _newPasswordController.text
                ? null
                : 'Las contraseñas no coinciden',
          ),
          const SizedBox(height: 20),
          CustomButton(
            text: 'Cambiar contraseña',
            isLoading: _loading,
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
            onPressed: _loading ? null : _changePassword,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _loading ? null : _sendCode,
                child: const Text('Reenviar código'),
              ),
              TextButton(
                onPressed: _loading
                    ? null
                    : () => setState(() => _codeSent = false),
                child: const Text('Usar otro correo'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required FormFieldValidator<String> validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: _hidePassword,
          validator: validator,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(
                _hidePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }
}
