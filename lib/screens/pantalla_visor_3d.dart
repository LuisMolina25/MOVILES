import 'dart:io';

import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../data/cuerpos_celestes.dart';
import '../models/cuerpo_celeste.dart';
import '../services/servicio_modelos.dart';
import '../widgets/panel_informacion.dart';

// ============================================================================
// PANTALLA VISOR 3D
// ============================================================================
// Muestra modelos .glb del sistema solar en un visor 3D interactivo sin AR.
// Usada como alternativa cuando ARCore no está disponible en el dispositivo.
// ============================================================================

class PantallaVisor3D extends StatefulWidget {
  const PantallaVisor3D({super.key});

  @override
  State<PantallaVisor3D> createState() => _PantallaVisor3DState();
}

class _PantallaVisor3DState extends State<PantallaVisor3D> {
  /// Cuerpo celeste actualmente visible en el visor (por defecto, el Sol).
  CuerpoCeleste _cuerpoActual = sol;

  /// Controla si la tarjeta con datos de la NASA está visible u oculta.
  bool _mostrarPanel = true;

  /// Mensaje de error cuando el archivo .glb no pudo cargarse; null si va bien.
  String? _errorCarga;

  /// Directorio donde `ServicioModelos` depositó los archivos .glb.
  Directory? _directorioModelos;

  /// true mientras se ejecuta `ServicioModelos.prepararModelos()`.
  bool _cargandoModelos = true;

  /// Error producido por `ServicioModelos.prepararModelos()`, si lo hubo.
  String? _errorServicio;

  @override
  void initState() {
    super.initState();
    _inicializarModelos();
  }

  Future<void> _inicializarModelos() async {
    try {
      final Directory dir = await ServicioModelos.prepararModelos();
      if (mounted) {
        setState(() {
          _directorioModelos = dir;
          _cargandoModelos = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorServicio = 'No se pudieron preparar los modelos: $e';
          _cargandoModelos = false;
        });
      }
    }
  }

  /// URI de archivo local para el modelo del cuerpo actual.
  String? get _uriModeloActual {
    if (_directorioModelos == null) return null;
    return 'file://${_directorioModelos!.path}/${_cuerpoActual.nombreArchivo}';
  }

  void _seleccionarCuerpo(CuerpoCeleste cuerpo) {
    setState(() {
      _cuerpoActual = cuerpo;
      _mostrarPanel = true;
      _errorCarga = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_errorServicio != null) {
      return _PantallaError(
        mensaje: _errorServicio!,
        onReintentar: () {
          setState(() {
            _errorServicio = null;
            _cargandoModelos = true;
          });
          _inicializarModelos();
        },
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: Stack(
        children: [
          // ── Columna principal ─────────────────────────────────────────────
          Column(
            children: [
              AppBar(
                title: const Text('Sistema Solar 3D'),
                backgroundColor: const Color(0xFF0A0E1A),
                foregroundColor: Colors.white,
                elevation: 0,
              ),

              // Área del visor 3D con rotación táctil, zoom y giro automático.
              Expanded(
                child: _cargandoModelos || _uriModeloActual == null
                    ? const Center(child: CircularProgressIndicator())
                    : ModelViewer(
                        key: ValueKey('${_cuerpoActual.id}_$_uriModeloActual'),
                        src: _uriModeloActual!,
                        alt: 'Modelo 3D de ${_cuerpoActual.nombre}',
                        ar: false,
                        backgroundColor: const Color(0xFF0A0E1A),
                        cameraControls: true,
                        disablePan: true,
                        cameraOrbit: '0deg 75deg auto',
                        autoRotate: true,
                        autoRotateDelay: 0,
                        javascriptChannels: {
                          JavascriptChannel(
                            'ModelErrorChannel',
                            onMessageReceived: (message) {
                              if (mounted) {
                                setState(() => _errorCarga = message.message);
                              }
                            },
                          ),
                        },
                        relatedJs: '''
                          document.addEventListener('DOMContentLoaded', function() {
                            var mv = document.querySelector('model-viewer');
                            if (mv) {
                              mv.addEventListener('error', function(e) {
                                var msg = e.detail ? JSON.stringify(e.detail) : 'Error al cargar el modelo';
                                if (window.ModelErrorChannel) {
                                  ModelErrorChannel.postMessage(msg);
                                }
                              });
                            }
                          });
                        ''',
                      ),
              ),

              // Selector horizontal de cuerpos celestes.
              _SelectorCuerpos(
                cuerpoActual: _cuerpoActual,
                onSeleccionar: _seleccionarCuerpo,
              ),
            ],
          ),

          // ── Superposición de error de carga de GLB ────────────────────────
          if (_errorCarga != null)
            _SuperposicionError(
              nombreCuerpo: _cuerpoActual.nombre,
              mensaje: _errorCarga!,
            ),

          // ── Panel de información o botón flotante para reabrirlo ──────────
          if (_mostrarPanel)
            Positioned(
              left: 0,
              right: 0,
              bottom: _SelectorCuerpos.altura,
              child: PanelInformacion(
                cuerpo: _cuerpoActual,
                onCerrar: () => setState(() => _mostrarPanel = false),
              ),
            )
          else
            Positioned(
              right: 16,
              bottom: _SelectorCuerpos.altura + 16,
              child: FloatingActionButton.small(
                heroTag: 'btn_mostrar_info_3d',
                tooltip: 'Ver información de ${_cuerpoActual.nombre}',
                onPressed: () => setState(() => _mostrarPanel = true),
                child: const Icon(Icons.info_outline_rounded),
              ),
            ),
        ],
      ),
    );
  }
}

// ============================================================================
// _SelectorCuerpos
// ============================================================================

class _SelectorCuerpos extends StatelessWidget {
  const _SelectorCuerpos({
    required this.cuerpoActual,
    required this.onSeleccionar,
  });

  final CuerpoCeleste cuerpoActual;
  final void Function(CuerpoCeleste) onSeleccionar;

  static const double altura = 60.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: altura,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        itemCount: cuerposCelestes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final CuerpoCeleste cuerpo = cuerposCelestes[index];
          final bool seleccionado = cuerpo.id == cuerpoActual.id;
          return ActionChip(
            label: Text(cuerpo.nombre),
            backgroundColor: seleccionado
                ? cuerpo.color.withValues(alpha: 0.85)
                : const Color(0xFF1A2035),
            labelStyle: TextStyle(
              color: seleccionado ? Colors.black87 : Colors.white70,
              fontWeight: seleccionado ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
            onPressed: () => onSeleccionar(cuerpo),
          );
        },
      ),
    );
  }
}

// ============================================================================
// _SuperposicionError
// ============================================================================

class _SuperposicionError extends StatelessWidget {
  const _SuperposicionError({
    required this.nombreCuerpo,
    required this.mensaje,
  });

  final String nombreCuerpo;
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      bottom: _SelectorCuerpos.altura,
      child: IgnorePointer(
        child: Container(
          color: Colors.black54,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                'No se pudo cargar el modelo de $nombreCuerpo.\nElige otro cuerpo.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              if (mensaje.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  mensaje,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// _PantallaError
// ============================================================================

class _PantallaError extends StatelessWidget {
  const _PantallaError({
    required this.mensaje,
    required this.onReintentar,
  });

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: Colors.redAccent, size: 64),
              const SizedBox(height: 16),
              const Text(
                'Error al iniciar el visor 3D',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}