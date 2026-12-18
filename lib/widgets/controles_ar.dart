import 'package:flutter/material.dart';

/// ============================================================================
/// CONTROLES DE LA ESCENA AR
/// ============================================================================
/// Fila de botones flotantes sobre la vista AR:
///   - Pausar / reanudar el movimiento orbital.
///   - Ajustar el umbral de proximidad (distancia a la que aparece la info).
///   - Reiniciar la escena (quitar el sistema y volver a colocarlo).
/// ============================================================================
class ControlesAr extends StatelessWidget {
  const ControlesAr({
    super.key,
    required this.orbitaEnPausa,
    required this.escenaColocada,
    required this.onPausarReanudar,
    required this.onAjustarUmbral,
    required this.onReiniciar,
  });

  /// true si el movimiento orbital está detenido.
  final bool orbitaEnPausa;

  /// true si el sistema solar ya está colocado en la escena.
  final bool escenaColocada;

  final VoidCallback onPausarReanudar;
  final VoidCallback onAjustarUmbral;
  final VoidCallback onReiniciar;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _BotonControl(
          tooltip: orbitaEnPausa ? 'Reanudar órbitas' : 'Pausar órbitas',
          icono: orbitaEnPausa ? Icons.play_arrow_rounded : Icons.pause_rounded,
          activo: escenaColocada,
          onPressed: escenaColocada ? onPausarReanudar : null,
        ),
        const SizedBox(width: 10),
        _BotonControl(
          tooltip: 'Ajustar umbral de proximidad',
          icono: Icons.tune_rounded,
          activo: true,
          onPressed: onAjustarUmbral,
        ),
        const SizedBox(width: 10),
        _BotonControl(
          tooltip: 'Reiniciar escena',
          icono: Icons.refresh_rounded,
          activo: escenaColocada,
          onPressed: escenaColocada ? onReiniciar : null,
        ),
      ],
    );
  }
}

/// Botón circular con estilo "vidrio" usado en los controles AR.
class _BotonControl extends StatelessWidget {
  const _BotonControl({
    required this.tooltip,
    required this.icono,
    required this.activo,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icono;
  final bool activo;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: const Color(0xCC141930),
        shape: const CircleBorder(),
        child: IconButton(
          onPressed: onPressed,
          icon: Icon(icono),
          color: activo ? Colors.white : Colors.white38,
          iconSize: 26,
          padding: const EdgeInsets.all(12),
        ),
      ),
    );
  }
}
