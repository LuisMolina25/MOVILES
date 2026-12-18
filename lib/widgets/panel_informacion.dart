import 'package:flutter/material.dart';

import '../models/cuerpo_celeste.dart';

/// ============================================================================
/// PANEL DE INFORMACIÓN
/// ============================================================================
/// Tarjeta flotante que muestra los datos astronómicos de un cuerpo celeste.
/// Aparece sobre la vista AR cuando el usuario se acerca a un cuerpo o lo toca.
/// ============================================================================
class PanelInformacion extends StatelessWidget {
  const PanelInformacion({
    super.key,
    required this.cuerpo,
    required this.onCerrar,
  });

  final CuerpoCeleste cuerpo;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
        decoration: BoxDecoration(
          color: const Color(0xE6141930), // azul noche semitransparente
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 24,
              offset: Offset(0, -6),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabecera: color del cuerpo + nombre + tipo + botón de cierre.
              Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: cuerpo.color,
                      shape: BoxShape.circle,
                      boxShadow: cuerpo.esEmisivo
                          ? [
                              BoxShadow(
                                color: cuerpo.color.withValues(alpha: 0.8),
                                blurRadius: 12,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cuerpo.nombre,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          cuerpo.tipo.etiqueta.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.6,
                            color: esquema.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar información',
                    onPressed: onCerrar,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Ficha de datos astronómicos.
              _FilaDato(
                icono: Icons.straighten,
                etiqueta: 'Diámetro',
                valor: cuerpo.diametro,
              ),
              _FilaDato(
                icono: Icons.wb_sunny_outlined,
                etiqueta: 'Distancia al Sol',
                valor: cuerpo.distanciaAlSol,
              ),
              _FilaDato(
                icono: Icons.timelapse,
                etiqueta: 'Período orbital',
                valor: cuerpo.periodoOrbital,
              ),
              _FilaDato(
                icono: Icons.rotate_right,
                etiqueta: 'Rotación',
                valor: cuerpo.periodoRotacion,
              ),
              _FilaDato(
                icono: Icons.thermostat,
                etiqueta: 'Temperatura',
                valor: cuerpo.temperatura,
              ),
              _FilaDato(
                icono: Icons.circle_outlined,
                etiqueta: 'Lunas',
                valor: cuerpo.lunas,
              ),
              const SizedBox(height: 12),

              // Dato curioso destacado.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: esquema.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: esquema.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2, right: 10),
                      child: Text('💡', style: TextStyle(fontSize: 16)),
                    ),
                    Expanded(
                      child: Text(
                        cuerpo.datoCurioso,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fila de datos del panel: icono + etiqueta + valor.
class _FilaDato extends StatelessWidget {
  const _FilaDato({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 17, color: esquema.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(fontSize: 13.5, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
