import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/servicio_soporte_ar.dart';
import 'pantalla_ar.dart';
import 'pantalla_visor_3d.dart';

/// ============================================================================
/// PANTALLA DE INICIO
/// ============================================================================
class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key});

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  bool _comprobando = false;
  _EstadoSoporte? _estado;
  bool _modoVisor3D = false;

  @override
  void initState() {
    super.initState();
    _detectarSoporteInicial();
  }

  /// Comprueba en segundo plano si el dispositivo soporta ARCore al abrir.
  Future<void> _detectarSoporteInicial() async {
    try {
      final EstadoArCore estadoAr = await ServicioSoporteAr.comprobarArCore();
      if (!mounted) return;
      if (estadoAr == EstadoArCore.noCompatible ||
          estadoAr == EstadoArCore.error) {
        setState(() => _modoVisor3D = true);
      }
    } catch (_) {
      if (mounted) setState(() => _modoVisor3D = true);
    }
  }

  /// Abre directamente la pantalla del visor 3D táctil (sin cámara ni ARCore).
  void _abrirVisor3D() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PantallaVisor3D()),
    );
  }

  /// Muestra un aviso informativo breve y abre el visor 3D.
  void _entrarModo3DConAviso() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Modo 3D Interactivo activado: explora el sistema solar con gestos táctiles.',
          ),
          duration: Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    _abrirVisor3D();
  }

  /// Lanza la comprobación y abre AR o el visor 3D según el hardware.
  Future<void> _iniciarExperiencia() async {
    if (_modoVisor3D) {
      _abrirVisor3D();
      return;
    }

    setState(() {
      _comprobando = true;
      _estado = null;
    });

    // 1. Verificar compatibilidad con ARCore antes de pedir permisos de cámara.
    EstadoArCore estadoAr;
    try {
      estadoAr = await ServicioSoporteAr.comprobarArCore();
    } catch (_) {
      estadoAr = EstadoArCore.error;
    }
    if (!mounted) return;

    if (estadoAr == EstadoArCore.noCompatible ||
        estadoAr == EstadoArCore.error) {
      setState(() {
        _comprobando = false;
        _modoVisor3D = true;
      });
      _entrarModo3DConAviso();
      return;
    }

    // 2. Permiso de cámara (solo para dispositivos compatibles con ARCore).
    final bool camaraOk = await ServicioSoporteAr.pedirPermisoCamara();
    if (!mounted) return;
    if (!camaraOk) {
      setState(() {
        _comprobando = false;
        _estado = _EstadoSoporte(
          tipo: _TipoEstado.problema,
          titulo: 'Permiso de cámara necesario',
          mensaje:
              'La cámara es imprescindible para ver el sistema solar en '
              'realidad aumentada. Concede el permiso en los ajustes de la app.',
          accionEtiqueta: 'Abrir ajustes',
          accion: () => ServicioSoporteAr.abrirAjustes(),
        );
      });
      return;
    }

    switch (estadoAr) {
      case EstadoArCore.compatibleInstalado:
        setState(() => _comprobando = false);
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PantallaAr()),
        );
      case EstadoArCore.compatibleSinInstalar:
        setState(() {
          _comprobando = false;
          _estado = _EstadoSoporte(
            tipo: _TipoEstado.aviso,
            titulo: 'Falta instalar «Servicios de Google Play para RA»',
            mensaje:
                'Tu dispositivo es compatible con ARCore, pero el servicio no '
                'está instalado. Puedes instalarlo ahora mismo.',
            accionEtiqueta: 'Instalar',
            accion: _instalarArCore,
          );
        });
      case EstadoArCore.compatibleDesactualizado:
        setState(() {
          _comprobando = false;
          _estado = _EstadoSoporte(
            tipo: _TipoEstado.aviso,
            titulo: 'ARCore está desactualizado',
            mensaje:
                'Actualiza «Servicios de Google Play para RA» desde Google '
                'Play Store y vuelve a intentarlo.',
          );
        });
      case EstadoArCore.noCompatible:
      case EstadoArCore.error:
        setState(() {
          _comprobando = false;
          _modoVisor3D = true;
        });
        _entrarModo3DConAviso();
    }
  }

  Future<void> _instalarArCore() async {
    setState(() => _comprobando = true);
    await ServicioSoporteAr.instalarArCore();
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() => _comprobando = false);
    await _iniciarExperiencia();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _FondoEspacial()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(flex: 3),
                  Center(
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: esquema.primary.withValues(alpha: 0.16),
                        border: Border.all(
                          color: esquema.primary.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Icon(Icons.public_rounded,
                          size: 48, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Sistema Solar AR',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Explora el Sol, los 8 planetas y 7 lunas en realidad '
                    'aumentada. Coloca el sistema solar en tu habitación, '
                    'acércate a cada mundo y descubre sus secretos.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Chip('☀️ 8 planetas'),
                      _Chip('🌙 7 lunas'),
                      _Chip('📊 Datos reales de la NASA'),
                      _Chip('👆 Toca o acércate para saber más'),
                    ],
                  ),
                  const Spacer(flex: 2),
                  if (_estado != null) ...[
                    _TarjetaEstado(estado: _estado!),
                    const SizedBox(height: 14),
                  ],
                  ElevatedButton.icon(
                    onPressed: _comprobando
                        ? null
                        : (_modoVisor3D ? _abrirVisor3D : _iniciarExperiencia),
                    icon: _comprobando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Icon(
                            _modoVisor3D
                                ? Icons.threed_rotation_rounded
                                : Icons.view_in_ar_rounded,
                          ),
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        _comprobando
                            ? 'Comprobando dispositivo…'
                            : (_modoVisor3D
                                ? 'Explorar en 3D'
                                : 'Iniciar experiencia AR'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _modoVisor3D
                        ? 'Modo 3D interactivo activado para este dispositivo'
                        : 'Compatible con dispositivos Android con ARCore',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _TipoEstado { aviso, problema }

class _EstadoSoporte {
  const _EstadoSoporte({
    required this.tipo,
    required this.titulo,
    required this.mensaje,
    this.accionEtiqueta,
    this.accion,
  });

  final _TipoEstado tipo;
  final String titulo;
  final String mensaje;
  final String? accionEtiqueta;
  final VoidCallback? accion;
}

class _TarjetaEstado extends StatelessWidget {
  const _TarjetaEstado({required this.estado});

  final _EstadoSoporte estado;

  @override
  Widget build(BuildContext context) {
    final bool problema = estado.tipo == _TipoEstado.problema;
    final Color color =
        problema ? const Color(0xFFFF6B6B) : const Color(0xFFFFC56B);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                problema ? Icons.error_outline_rounded : Icons.info_outline,
                color: color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  estado.titulo,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            estado.mensaje,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
          if (estado.accionEtiqueta != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: estado.accion,
                icon: Icon(
                  problema ? Icons.settings_rounded : Icons.download_rounded,
                  size: 18,
                ),
                label: Text(estado.accionEtiqueta!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12.5,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _FondoEspacial extends StatelessWidget {
  const _FondoEspacial();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF070A16),
            Color(0xFF0E1330),
            Color(0xFF1A1040),
          ],
        ),
      ),
      child: CustomPaint(painter: _PintorEstrellas()),
    );
  }
}

class _PintorEstrellas extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final math.Random aleatorio = math.Random(42);
    final pintura = Paint()..color = Colors.white.withValues(alpha: 0.7);

    for (int i = 0; i < 110; i++) {
      final double x = aleatorio.nextDouble() * size.width;
      final double y = aleatorio.nextDouble() * size.height;
      final double radio = 0.4 + aleatorio.nextDouble() * 1.4;
      pintura.color =
          Colors.white.withValues(alpha: 0.25 + aleatorio.nextDouble() * 0.5);
      canvas.drawCircle(Offset(x, y), radio, pintura);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}