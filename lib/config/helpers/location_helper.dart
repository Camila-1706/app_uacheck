import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'app_exception.dart';

class LocationHelper {
  // Pide permiso si hace falta y devuelve la ubicación actual
  static Future<Position> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      throw const AppException('Activa el GPS de tu celular para continuar.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const AppException(
        'Necesitamos el permiso de ubicación para validar la asistencia.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      throw const AppException(
        'El permiso de ubicación está bloqueado. Actívalo en los ajustes del celular.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      // Android avisa si la ubicación viene de una app de ubicación falsa
      if (position.isMocked) {
        throw const AppException(
          'Detectamos una ubicación simulada. Desactívala para continuar.',
        );
      }
      return position;
    } on TimeoutException {
      throw const AppException(
        'No pudimos obtener tu ubicación. Sal a un lugar más abierto e intenta de nuevo.',
      );
    }
  }
}
