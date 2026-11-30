class SessionQrData {
  final String sessionId;
  final String token;

  const SessionQrData({required this.sessionId, required this.token});
}

class QrHelper {
  static const _sessionPrefix = 'UAC1';

  // Texto que va dentro del QR del docente: UAC1|idSesion|token
  static String buildSessionQr(String sessionId, String token) {
    return '$_sessionPrefix|$sessionId|$token';
  }

  // Devuelve null si el texto escaneado no es un QR de UACheck
  static SessionQrData? parseSessionQr(String rawText) {
    final parts = rawText.split('|');
    if (parts.length != 3 || parts[0] != _sessionPrefix) return null;
    return SessionQrData(sessionId: parts[1], token: parts[2]);
  }

  static const _studentPrefix = 'UAS1';

  // Texto que va dentro del QR del estudiante: UAS1|token
  static String buildStudentQr(String token) => '$_studentPrefix|$token';

  // Devuelve el token, o null si no es un carné de UACheck
  static String? parseStudentQr(String rawText) {
    final parts = rawText.split('|');
    if (parts.length != 2 || parts[0] != _studentPrefix) return null;
    return parts[1];
  }
}
