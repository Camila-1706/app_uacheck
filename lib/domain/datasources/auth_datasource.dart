import '../entities/user.dart';

import 'dart:typed_data';

abstract class AuthDatasource {
  Future<AppUser> login(String email, String password);

  Future<void> register({
    required String fullName,
    required String code,
    required String email,
    required String password,
    required UserRole role,
  });

  Future<AppUser?> getCurrentUser();

  Future<void> resetPassword(String email);

  Future<void> logout();

  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  });

  Future<AppUser> verifyRegistrationCode({
    required String email,
    required String code,
  });

  Future<void> resendRegistrationCode(String email);

  // Sube la foto de perfil del usuario con sesión iniciada
  Future<void> updatePhoto(Uint8List imageBytes);

  // Corrige el nombre y el código del usuario con sesión iniciada
  Future<void> updateProfile({required String fullName, required String code});
}
