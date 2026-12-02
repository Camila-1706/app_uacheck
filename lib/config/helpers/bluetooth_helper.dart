import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'app_exception.dart';

class BluetoothHelper {
  // Id de fabricante reservado para pruebas; con él reconocemos la señal de UACheck
  static const _manufacturerId = 0xFFFF;
  static const _searchSeconds = 8;

  static final _broadcaster = FlutterBlePeripheral();

  // La señal lleva: 8 primeros caracteres del id de la sesión + código del servidor.
  static String _sessionPrefix(String sessionId) => sessionId.substring(0, 8);

  // DOCENTE: revisa soporte, permiso y que el Bluetooth esté encendido
  static Future<bool> canBroadcast() async {
    try {
      if (!await _broadcaster.isSupported) return false;

      final permission = await _broadcaster.requestPermission();
      if (permission != PeripheralBluetoothState.granted) return false;

      // Si está apagado, Android le pregunta al docente si lo enciende
      return await _broadcaster.enableBluetooth(askUser: true);
    } catch (e) {
      debugPrint('Bluetooth no disponible: $e');
      return false;
    }
  }

  // DOCENTE: empieza a emitir la señal. Devuelve false si el celular no pudo
  static Future<bool> startBroadcast(
    String sessionId,
    String bluetoothCode,
  ) async {
    try {
      final message = '${_sessionPrefix(sessionId)}$bluetoothCode';
      await _broadcaster.start(
        advertiseData: AdvertiseDataCore(
          manufacturerId: _manufacturerId,
          manufacturerData: Uint8List.fromList(message.codeUnits),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('No se pudo emitir Bluetooth: $e');
      return false;
    }
  }

  // DOCENTE: deja de emitir (al salir de la pantalla del QR)
  static Future<void> stopBroadcast() async {
    try {
      await _broadcaster.stop();
    } catch (_) {
      // si ya estaba detenido no pasa nada
    }
  }

  // ESTUDIANTE: busca la señal del docente unos segundos.
  // Devuelve el código, o null si no la encontró
  static Future<String?> findTeacherCode(String sessionId) async {
    try {
      if (!await FlutterBluePlus.isSupported) {
        throw const AppException(
          'Tu celular no tiene Bluetooth. Pide al docente que escanee tu carné.',
        );
      }
      // Si está apagado, Android le pregunta al estudiante si lo enciende
      await FlutterBluePlus.turnOn();
    } on AppException {
      rethrow;
    } catch (e) {
      debugPrint('Bluetooth apagado o sin permiso: $e');
      throw const AppException(
        'Enciende el Bluetooth para registrar tu asistencia.',
      );
    }

    final prefix = _sessionPrefix(sessionId);
    String? foundCode;

    final subscription = FlutterBluePlus.scanResults.listen((results) {
      for (final result in results) {
        final data = result.advertisementData.manufacturerData[_manufacturerId];
        if (data == null) continue;

        final message = String.fromCharCodes(data);
        if (message.startsWith(prefix)) {
          foundCode = message.substring(prefix.length);
        }
      }
    });

    try {
      await FlutterBluePlus.startScan(withMsd: [MsdFilter(_manufacturerId)]);

      // Revisa cada cuarto de segundo hasta encontrarla o agotar el tiempo
      for (var i = 0; i < _searchSeconds * 4 && foundCode == null; i++) {
        await Future.delayed(const Duration(milliseconds: 250));
      }
    } catch (e) {
      debugPrint('Error buscando Bluetooth: $e');
      throw const AppException(
        'No se pudo usar el Bluetooth. Revisa los permisos de la app.',
      );
    } finally {
      await FlutterBluePlus.stopScan();
      await subscription.cancel();
    }

    return foundCode;
  }
}
