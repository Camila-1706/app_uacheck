import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

// Lo que se ve en lugar de la cámara cuando no se puede abrir
class ScannerErrorView extends StatelessWidget {
  final MobileScannerException error;

  const ScannerErrorView({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    final isPermissionDenied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;

    final message = isPermissionDenied
        ? 'Necesitamos permiso de cámara para escanear.'
        : 'No se pudo abrir la cámara. Cierra otras apps que la usen e intenta de nuevo.';

    return Container(
      color: const Color(0xFF26332D),
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.no_photography_outlined,
            color: Colors.white,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
          if (isPermissionDenied) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Geolocator.openAppSettings(),
              child: const Text('Abrir ajustes'),
            ),
          ],
        ],
      ),
    );
  }
}
