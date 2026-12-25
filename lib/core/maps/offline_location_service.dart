import 'dart:io';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

/// Resultado de comprobación de soporte OpenGL ES en Android.
class GlEsInfo {
  const GlEsInfo({
    required this.major,
    required this.minor,
    required this.label,
  });

  final int major;
  final int minor;
  final String label;

  /// MapLibre requiere OpenGL ES 3.0 o superior.
  bool get supportsMapLibre => major >= 3;
}

/// Lectura GPS offline mediante `LocationManager` nativo (sin Google Play Services).
class OfflineLocationService {
  const OfflineLocationService();

  static const MethodChannel _channel =
      MethodChannel('com.refugiooffline.app/storage');

  /// Comprueba la versión OpenGL ES del dispositivo antes de instanciar MapLibre.
  Future<GlEsInfo> checkOpenGlEsSupport() async {
    if (!Platform.isAndroid) {
      return const GlEsInfo(major: 3, minor: 0, label: '3.0');
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getGlEsVersion',
      );
      final major = (result?['major'] as num?)?.toInt() ?? 3;
      final minor = (result?['minor'] as num?)?.toInt() ?? 0;
      final label = (result?['label'] as String?) ?? '$major.$minor';
      return GlEsInfo(major: major, minor: minor, label: label);
    } on PlatformException {
      return const GlEsInfo(major: 3, minor: 0, label: 'desconocida');
    } on MissingPluginException {
      return const GlEsInfo(major: 3, minor: 0, label: 'desconocida');
    }
  }

  /// Obtiene la ubicación usando el chip GPS del hardware sin requerir Internet.
  Future<Position> getCurrentOfflinePosition({
    Duration timeLimit = const Duration(seconds: 25),
  }) async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const LocationServiceDisabledException();
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const PermissionDeniedException(
        'Permiso de ubicación denegado. Actívalo para usar GPS offline.',
      );
    }

    final LocationSettings settings = Platform.isAndroid
        ? AndroidSettings(
            forceLocationManager: true,
            accuracy: LocationAccuracy.high,
            timeLimit: timeLimit,
          )
        : LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: timeLimit,
          );

    return Geolocator.getCurrentPosition(locationSettings: settings);
  }
}
