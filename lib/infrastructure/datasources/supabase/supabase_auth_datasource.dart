import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../config/helpers/app_exception.dart';
import '../../../domain/datasources/auth_datasource.dart';
import '../../../domain/entities/user.dart';
import '../../mappers/user_mapper.dart';
import '../../models/user_model.dart';

class SupabaseAuthDatasource implements AuthDatasource {
  // Atajo para no escribir Supabase.instance.client cada vez
  SupabaseClient get _client => Supabase.instance.client;

  Future<AppUser> _loadProfile(String uid) async {
    Map<String, dynamic>? row;

    try {
      row = await _client.from('users').select().eq('id', uid).maybeSingle();
    } on PostgrestException catch (e) {
      debugPrint('Error leyendo perfil: ${e.code} - ${e.message}');
      throw AppException(_dbMessage(e));
    } catch (e) {
      debugPrint('Error de red leyendo perfil: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }

    if (row == null) {
      // Verificó el correo pero el perfil no alcanzó a guardarse: se crea ahora
      final authUser = _client.auth.currentUser;
      if (authUser != null && authUser.userMetadata?['code'] != null) {
        return _createProfile(authUser);
      }
      await _client.auth.signOut();
      throw const AppException('No se encontró el perfil de tu cuenta.');
    }

    final model = UserModel.fromMap(uid, row);
    return UserMapper.toEntity(model);
  }

  @override
  Future<AppUser> login(String email, String password) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final authUser = response.user;
      if (authUser == null) {
        throw const AppException('No se pudo iniciar sesión.');
      }

      return await _loadProfile(authUser.id);
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    }
  }

  @override
  Future<void> register({
    required String fullName,
    required String code,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    String roleText = 'student';
    if (role == UserRole.teacher) roleText = 'teacher';

    // El servidor revisa que el código esté libre y que el correo corresponda
    try {
      final serverError = await _client.rpc(
        'check_registration',
        params: {
          'p_code': code.trim(),
          'p_email': email.trim().toLowerCase(),
          'p_role': roleText,
        },
      );
      if (serverError != null) throw AppException(serverError as String);
    } on PostgrestException catch (e) {
      debugPrint('Error revisando registro: ${e.code} - ${e.message}');
      throw AppException(_dbMessage(e));
    }
    try {
      // Los datos del perfil se guardan en la cuenta hasta que verifique el código
      await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'code': code.trim(),
          'role': roleText,
        },
      );
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    }
  }

  // Crea la fila en users con los datos que se guardaron al registrarse
  Future<AppUser> _createProfile(User authUser) async {
    final metadata = authUser.userMetadata ?? {};

    String roleText = 'student';
    String program = 'Programa por definir';
    if (metadata['role'] == 'teacher') {
      roleText = 'teacher';
      program = 'Facultad por definir';
    }

    final model = UserModel(
      id: authUser.id,
      fullName: (metadata['full_name'] ?? '') as String,
      code: (metadata['code'] ?? '') as String,
      email: (authUser.email ?? '').toLowerCase(),
      role: roleText,
      program: program,
      campus: 'Florencia',
    );

    final data = model.toMap();
    data['id'] = authUser.id;

    try {
      await _client.from('users').insert(data);
    } on PostgrestException catch (e) {
      debugPrint('Error guardando perfil: ${e.code} - ${e.message}');
      await _client.auth.signOut();
      throw AppException(_dbMessage(e));
    }

    return UserMapper.toEntity(model);
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    return _loadProfile(authUser.id);
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    }
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  String _dbMessage(PostgrestException e) {
    // P0001 = errores escritos en las funciones SQL: ya vienen listos para mostrar
    if (e.code == 'P0001') return e.message;
    // 23505 = dato repetido - código o correo ya existen
    if (e.code == '23505') {
      final text = e.message.toLowerCase();
      if (text.contains('code')) return 'Ya existe una cuenta con ese código.';
      if (text.contains('email')) return 'Ya existe una cuenta con ese correo.';
      return 'Ya existe una cuenta con esos datos.';
    }
    // 42501 = Supabase bloqueó la operación por las políticas RLS
    if (e.code == '42501') {
      return 'Sin permiso en la tabla users. Revisa las políticas (RLS).';
    }
    // 42P01 = la tabla no existe
    if (e.code == '42P01') {
      return 'La tabla users no existe en Supabase.';
    }
    return 'No se pudo acceder a los datos del perfil.';
  }

  String _authMessage(String raw) {
    debugPrint('Auth error: $raw');
    final t = raw.toLowerCase();
    if (t.contains('invalid login')) return 'Correo o contraseña incorrectos.';
    if (t.contains('already registered')) {
      return 'Ya existe una cuenta con ese correo.';
    }
    if (t.contains('not confirmed')) {
      return 'Tu correo no está verificado. Regístrate otra vez con el mismo correo para recibir un código nuevo.';
    }
    if (t.contains('rate limit') || t.contains('too many')) {
      return 'Demasiados intentos. Espera un momento.';
    }
    if (t.contains('different from the old')) {
      return 'La nueva contraseña debe ser diferente a la anterior.';
    }
    if (t.contains('not authorized')) {
      return 'Este correo aún no puede recibir mensajes. Revisa el SMTP de Supabase.';
    }
    if (t.contains('token') || t.contains('otp') || t.contains('expired')) {
      return 'El código es incorrecto o venció. Pídelo de nuevo.';
    }
    if (t.contains('password')) {
      return 'La contraseña no cumple los requisitos.';
    }
    if (t.contains('clientexception') ||
        t.contains('socket') ||
        t.contains('host lookup') ||
        t.contains('network') ||
        t.contains('fetch')) {
      return 'No se pudo conectar con Supabase. Revisa tu internet y la URL.';
    }
    return 'No se pudo completar la operación.';
  }

  @override
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      // Verificar el código abre una sesión temporal de recuperación
      await _client.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.recovery,
      );

      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    } finally {
      await _client.auth.signOut();
    }
  }

  @override
  Future<AppUser> verifyRegistrationCode({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _client.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: code.trim(),
        type: OtpType.email,
      );

      final authUser = response.user;
      if (authUser == null) {
        throw const AppException('No se pudo verificar el código.');
      }

      // Como aún no tiene fila en users, _loadProfile la crea
      return await _loadProfile(authUser.id);
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    }
  }

  @override
  Future<void> resendRegistrationCode(String email) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email.trim().toLowerCase(),
      );
    } on AuthException catch (e) {
      throw AppException(_authMessage(e.message));
    }
  }

  @override
  Future<void> updatePhoto(Uint8List imageBytes) async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      throw const AppException('Tu sesión expiró. Inicia sesión de nuevo.');
    }

    // Cada usuario tiene un solo archivo: <su id>.jpg (si ya existe, se reemplaza)
    final filePath = '${authUser.id}.jpg';

    try {
      await _client.storage
          .from('avatars')
          .uploadBinary(
            filePath,
            imageBytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );

      // El ?v= cambia en cada subida para que el celular no muestre la foto vieja
      final publicUrl = _client.storage.from('avatars').getPublicUrl(filePath);
      final photoUrl = '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

      await _client.rpc('set_my_photo', params: {'p_url': photoUrl});
    } on StorageException catch (e) {
      debugPrint('Error subiendo foto: ${e.statusCode} - ${e.message}');
      throw const AppException('No se pudo subir la foto. Intenta de nuevo.');
    } on PostgrestException catch (e) {
      debugPrint('Error guardando foto: ${e.code} - ${e.message}');
      throw AppException(_dbMessage(e));
    } catch (e) {
      debugPrint('Error de red subiendo foto: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }

  @override
  Future<void> updateProfile({
    required String fullName,
    required String code,
  }) async {
    try {
      // El servidor valida que el código no sea de otra persona
      await _client.rpc(
        'update_my_profile',
        params: {'p_full_name': fullName.trim(), 'p_code': code.trim()},
      );
    } on PostgrestException catch (e) {
      debugPrint('Error editando perfil: ${e.code} - ${e.message}');
      throw AppException(_dbMessage(e));
    } catch (e) {
      debugPrint('Error de red editando perfil: $e');
      throw const AppException(
        'No se pudo conectar. Revisa tu internet e intenta de nuevo.',
      );
    }
  }
}
