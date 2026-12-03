import 'dart:typed_data';

import '../../config/helpers/app_exception.dart';
import '../../config/helpers/validators.dart';
import '../../domain/datasources/auth_datasource.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthDatasource datasource;
  AuthRepositoryImpl(this.datasource);

  @override
  Future<AppUser> login(String email, String password, UserRole role) async {
    final user = await datasource.login(email, password);

    if (user.role != role) {
      await datasource.logout();
      final real = user.isTeacher ? 'docente' : 'estudiante';
      throw AppException(
        'Esta cuenta es de $real. Regresa y elige "Soy $real".',
      );
    }
    return user;
  }

  @override
  Future<void> register({
    required String fullName,
    required String code,
    required String email,
    required String password,
    required UserRole role,
  }) {
    // Las mismas reglas del formulario, por si llegan datos sin validar
    final error =
        Validators.fullName(fullName) ??
        Validators.userCode(code) ??
        Validators.institutionalEmail(email) ??
        Validators.newPassword(password);
    if (error != null) throw AppException(error);

    return datasource.register(
      fullName: fullName,
      code: code,
      email: email,
      password: password,
      role: role,
    );
  }

  @override
  Future<AppUser> verifyRegistrationCode({
    required String email,
    required String code,
  }) {
    if (!RegExp(r'^[0-9]{6,10}$').hasMatch(code.trim())) {
      throw const AppException('Escribe el código que llegó a tu correo.');
    }
    return datasource.verifyRegistrationCode(email: email, code: code);
  }

  @override
  Future<void> resendRegistrationCode(String email) =>
      datasource.resendRegistrationCode(email);

  @override
  Future<AppUser?> getCurrentUser() => datasource.getCurrentUser();

  @override
  Future<void> resetPassword(String email) => datasource.resetPassword(email);

  @override
  Future<void> logout() => datasource.logout();

  @override
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) {
    // Reglas: el código son solo números y la contraseña cumple los requisitos
    if (!RegExp(r'^[0-9]{6,10}$').hasMatch(code.trim())) {
      throw const AppException('Escribe el código que llegó a tu correo.');
    }
    final passwordError = Validators.newPassword(newPassword);
    if (passwordError != null) throw AppException(passwordError);

    return datasource.resetPasswordWithCode(
      email: email,
      code: code,
      newPassword: newPassword,
    );
  }

  @override
  Future<void> updatePhoto(Uint8List imageBytes) {
    if (imageBytes.length > 2 * 1024 * 1024) {
      throw const AppException('La foto es muy pesada (máximo 2 MB).');
    }
    return datasource.updatePhoto(imageBytes);
  }

  @override
  Future<void> updateProfile({required String fullName, required String code}) {
    return datasource.updateProfile(fullName: fullName, code: code);
  }
}
