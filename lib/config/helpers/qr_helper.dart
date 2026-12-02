class SessionQrData {
  final String sessionId;
  final String token;
  final bool usesBluetooth; // el docente está emitiendo la señal Bluetooth

  const SessionQrData({
    required this.sessionId,
    required this.token,
    required this.usesBluetooth,
  });
}

class QrHelper {
  static const _sessionPrefix = 'UAC1';

  // Texto que va dentro del QR del docente: UAC1|idSesion|token|B
  // (la B solo va si el docente está emitiendo Bluetooth)
  static String buildSessionQr(
    String sessionId,
    String token, {
    bool usesBluetooth = false,
  }) {
    final qrText = '$_sessionPrefix|$sessionId|$token';
    return usesBluetooth ? '$qrText|B' : qrText;
  }

  // Devuelve null si el texto escaneado no es un QR de UACheck
  static SessionQrData? parseSessionQr(String rawText) {
    final parts = rawText.split('|');
    if (parts.length < 3 || parts.length > 4) return null;
    if (parts[0] != _sessionPrefix) return null;

    return SessionQrData(
      sessionId: parts[1],
      token: parts[2],
      usesBluetooth: parts.length == 4 && parts[3] == 'B',
    );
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
