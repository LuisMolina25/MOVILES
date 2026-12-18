import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Estado de compatibilidad del dispositivo con ARCore
/// ("Servicios de Google Play para RA").
enum EstadoArCore {
  /// ARCore está instalado y el dispositivo es compatible: todo listo.
  compatibleInstalado,

  /// El dispositivo es compatible pero falta instalar ARCore.
  compatibleSinInstalar,

  /// ARCore está instalado pero desactualizado.
  compatibleDesactualizado,

  /// El dispositivo no es compatible con ARCore.
  noCompatible,

  /// No se pudo consultar el estado (p. ej. error de plataforma).
  error,
}

/// ============================================================================
/// SERVICIO DE SOPORTE AR
/// ============================================================================
/// Consulta al código nativo (MainActivity.kt) la disponibilidad de ARCore
/// mediante un MethodChannel propio, y gestiona el permiso de cámara.
///
/// ARCore se comprueba ANTES de abrir la pantalla AR para poder mostrar
/// mensajes claros en español si el dispositivo no es compatible.
/// ============================================================================
class ServicioSoporteAr {
  ServicioSoporteAr._();

  /// Canal nativo declarado en `MainActivity.kt`.
  static const MethodChannel _canal = MethodChannel('sistema_solar_ar/arcore');

  /// Comprueba si el dispositivo soporta ARCore.
  static Future<EstadoArCore> comprobarArCore() async {
    try {
      final int? resultado = await _canal.invokeMethod<int>('comprobarSoporte');
      return switch (resultado) {
        0 => EstadoArCore.compatibleInstalado,
        1 => EstadoArCore.compatibleSinInstalar,
        2 => EstadoArCore.compatibleDesactualizado,
        3 => EstadoArCore.error,
        _ => EstadoArCore.noCompatible,
      };
    } on PlatformException {
      return EstadoArCore.error;
    } on MissingPluginException {
      // Ocurre si la app se ejecuta sin el canal nativo (p. ej. en escritorio).
      return EstadoArCore.error;
    }
  }

  /// Pide al sistema que instale "Servicios de Google Play para RA".
  /// Devuelve true si el diálogo de instalación pudo abrirse.
  static Future<bool> instalarArCore() async {
    try {
      return await _canal.invokeMethod<bool>('instalarArcore') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Devuelve true si el permiso de cámara está concedido.
  static Future<bool> camaraConcedida() async {
    return (await Permission.camera.status).isGranted;
  }

  /// Solicita el permiso de cámara (si hace falta) y devuelve si fue concedido.
  static Future<bool> pedirPermisoCamara() async {
    var estado = await Permission.camera.status;
    if (!estado.isGranted) {
      estado = await Permission.camera.request();
    }
    return estado.isGranted;
  }

  /// Abre la pantalla de ajustes de la app (para permisos denegados).
  static Future<void> abrirAjustes() async {
    await openAppSettings();
  }
}
