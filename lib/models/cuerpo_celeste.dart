import 'package:flutter/material.dart';

/// Tipo de cuerpo celeste mostrado en la experiencia AR.
enum TipoCuerpo { estrella, planeta, luna }

/// Extensión para obtener la etiqueta en español de cada tipo.
extension TipoCuerpoEtiqueta on TipoCuerpo {
  String get etiqueta => switch (this) {
        TipoCuerpo.estrella => 'Estrella',
        TipoCuerpo.planeta => 'Planeta',
        TipoCuerpo.luna => 'Luna',
      };
}

/// Modelo de un cuerpo celeste.
///
/// Combina dos tipos de información:
///  - **Datos astronómicos reales** (en español), mostrados en el panel de
///    información cuando el usuario se acerca o toca el cuerpo.
///  - **Parámetros de la escena AR**: tamaño, órbita y velocidades de
///    animación en una escala artística pensada para una habitación, además
///    del color de la esfera de reemplazo cuando no existe un modelo .glb.
class CuerpoCeleste {
  const CuerpoCeleste({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.diametro,
    required this.distanciaAlSol,
    required this.periodoOrbital,
    required this.periodoRotacion,
    required this.temperatura,
    required this.lunas,
    required this.datoCurioso,
    required this.color,
    required this.esEmisivo,
    required this.radioEscena,
    required this.radioOrbita,
    required this.velocidadOrbital,
    required this.velocidadRotacion,
    this.orbitaA,
    this.inclinacionEje,
    this.tieneAnillos = false,
    this.factorEscalaModelo = 1.0,
    this.faseInicial = 0.0,
  });

  /// Identificador único del cuerpo.
  /// También es el nombre del archivo .glb (sin extensión) en `assets/models/`.
  final String id;

  /// Nombre en español.
  final String nombre;

  /// Tipo de cuerpo celeste.
  final TipoCuerpo tipo;

  // ----------------------------------------------------------------------
  // Datos astronómicos reales (se muestran en el panel de información).
  // ----------------------------------------------------------------------

  /// Diámetro ecuatorial.
  final String diametro;

  /// Distancia al Sol (o al planeta anfitrión, en el caso de las lunas).
  final String distanciaAlSol;

  /// Período orbital (tiempo que tarda en dar una vuelta completa).
  final String periodoOrbital;

  /// Período de rotación (tiempo que tarda en girar sobre su eje).
  final String periodoRotacion;

  /// Temperatura aproximada.
  final String temperatura;

  /// Número de lunas (o texto descriptivo).
  final String lunas;

  /// Un dato curioso del cuerpo.
  final String datoCurioso;

  // ----------------------------------------------------------------------
  // Parámetros de la escena AR (escala artística de habitación).
  // ----------------------------------------------------------------------

  /// Color de la esfera de reemplazo cuando no existe el modelo .glb.
  final Color color;

  /// Si el material emite luz propia (el Sol).
  final bool esEmisivo;

  /// Radio del cuerpo en metros dentro de la escena AR.
  final double radioEscena;

  /// Radio de su órbita alrededor del Sol en metros.
  /// Vale 0 para el propio Sol.
  final double radioOrbita;

  /// Velocidad angular orbital en rad/s (artística, no a escala).
  final double velocidadOrbital;

  /// Velocidad angular de rotación sobre su eje en rad/s (artística).
  final double velocidadRotacion;

  /// id del cuerpo alrededor del cual orbita (solo para lunas).
  final String? orbitaA;

  /// Inclinación del eje de rotación en radianes (p. ej. Urano ≈ 98°).
  /// Si es null, el eje es vertical.
  final double? inclinacionEje;

  /// Si se dibuja un anillo decorativo (Saturno).
  final bool tieneAnillos;

  /// Factor de escala del modelo .glb real para que su tamaño coincida con
  /// [radioEscena]. Ajústalo si el modelo descargado viene muy grande o chico.
  final double factorEscalaModelo;

  /// Fase inicial de la órbita (reparte los cuerpos por su órbita).
  final double faseInicial;

  /// Nombre del archivo .glb esperado en `assets/models/`.
  String get nombreArchivo => '$id.glb';

  /// Escala que se aplica al nodo AR:
  /// - Esfera de reemplazo (radio 1 m) → coincide con [radioEscena].
  /// - Modelo .glb real → se ajusta con [factorEscalaModelo].
  double get escalaNodo => radioEscena * factorEscalaModelo;
}
