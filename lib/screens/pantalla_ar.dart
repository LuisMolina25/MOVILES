import 'dart:async';
import 'dart:math' as math;

import 'package:ar_flutter_plugin/ar_flutter_plugin.dart';
import 'package:ar_flutter_plugin/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin/datatypes/node_types.dart';
import 'package:ar_flutter_plugin/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin/models/ar_anchor.dart';
import 'package:ar_flutter_plugin/models/ar_hittest_result.dart';
import 'package:ar_flutter_plugin/models/ar_node.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

import '../data/cuerpos_celestes.dart';
import '../models/cuerpo_celeste.dart';
import '../services/servicio_modelos.dart';
import '../widgets/controles_ar.dart';
import '../widgets/panel_informacion.dart';

/// ============================================================================
/// PANTALLA AR
/// ============================================================================
/// Muestra la cámara con realidad aumentada:
///   1. El usuario toca una superficie para colocar el sistema solar.
///   2. Los planetas orbitan el Sol (animación artística) y giran sobre su eje.
///   3. Al acercarse a un cuerpo (o tocarlo) se muestra su panel de datos,
///      con histéresis para evitar parpadeos.
///   4. Botones para pausar/reanudar órbitas, ajustar el umbral de proximidad
///      y reiniciar la escena.
/// ============================================================================
class PantallaAr extends StatefulWidget {
  const PantallaAr({super.key});

  @override
  State<PantallaAr> createState() => _PantallaArState();
}

class _PantallaArState extends State<PantallaAr> {
  // ----------------------------------------------------------------------
  // Managers del plugin AR.
  // ----------------------------------------------------------------------
  ARSessionManager? _sessionManager;
  ARObjectManager? _objectManager;
  ARAnchorManager? _anchorManager;

  // ----------------------------------------------------------------------
  // Estado de preparación de modelos.
  // ----------------------------------------------------------------------
  bool _preparandoModelos = true;
  String? _errorModelos;

  // ----------------------------------------------------------------------
  // Estado de la escena.
  // ----------------------------------------------------------------------
  bool _escenaColocada = false;

  /// Evita colocar dos escenas si el usuario toca varias veces mientras los
  /// modelos de la primera colocación todavía se están cargando.
  bool _colocando = false;

  ARPlaneAnchor? _ancla;
  final Map<String, ARNode> _nodos = {}; // id de cuerpo → nodo AR
  ARNode? _nodoAnillo; // anillo decorativo de Saturno

  /// Número de planos que ARCore está siguiendo (feedback de detección).
  int _planosDetectados = 0;
  bool _consultandoPlanos = false;

  /// true cuando la tarjeta de instrucciones se ha ocultado automáticamente
  /// tras detectar el primer plano.
  bool _instruccionesOcultas = false;

  /// Posición mundial actual de cada cuerpo (para el cálculo de proximidad).
  final Map<String, Vector3> _posiciones = {};

  /// Posición mundial del centro del Sol (= posición del ancla + radio).
  late Vector3 _posicionSol;

  /// Tiempo de animación acumulado (avanza solo con las órbitas activas).
  double _tiempo = 0;

  /// true si el movimiento orbital está en pausa.
  bool _orbitaEnPausa = false;

  // ----------------------------------------------------------------------
  // Proximidad e información.
  // ----------------------------------------------------------------------
  /// Umbral de entrada: a menos de esta distancia (a la superficie del
  /// cuerpo) se muestra el panel.
  double _umbralEntrada = 0.5;

  /// Umbral de salida = entrada + histéresis (evita parpadeos al borde).
  double get _umbralSalida => _umbralEntrada + 0.25;

  /// Cuerpo seleccionado por proximidad.
  CuerpoCeleste? _cuerpoCercano;

  /// Cuerpo seleccionado por toque (tiene prioridad sobre la proximidad).
  CuerpoCeleste? _cuerpoTocado;

  /// Cuerpo descartado con el botón de cierre (se ignora hasta alejarse).
  CuerpoCeleste? _cuerpoDescartado;
  bool _proximidadSilenciada = false;

  /// Último instante en que se recibió un toque sobre un nodo (anti-rebotes).
  DateTime? _ultimoToqueNodo;

  // ----------------------------------------------------------------------
  // Colocación asistida ("Colocar frente a mí").
  // ----------------------------------------------------------------------
  bool _mostrarBotonColocar = false;
  Timer? _timerColocar;

  // ----------------------------------------------------------------------
  // Bucle de animación (10 Hz).
  // ----------------------------------------------------------------------
  Timer? _temporizador;
  int _contadorTicks = 0;

  @override
  void initState() {
    super.initState();
    _prepararModelos();
    _verificarPermisoCamara();
    _temporizador = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _tick(),
    );
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _timerColocar?.cancel();
    // Liberar la sesión AR nativa antes de cerrar la pantalla.
    _sessionManager?.dispose();
    super.dispose();
  }

  // ======================================================================
  // VERIFICACIÓN DE PERMISO DE CÁMARA
  // ======================================================================

  /// Comprueba si el permiso de cámara está concedido. Si no lo está,
  /// navega de vuelta a [PantallaInicio] y muestra un aviso, sin llegar
  /// a construir [ARView] (Requisito 2.4).
  Future<void> _verificarPermisoCamara() async {
    final PermissionStatus estado = await Permission.camera.status;
    if (!mounted) return;
    if (estado != PermissionStatus.granted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Se necesita permiso de cámara para la experiencia AR. '
                'Concédelo en los ajustes.',
              ),
            ),
          );
        }
      });
    }
  }

  // ======================================================================
  // PREPARACIÓN DE MODELOS
  // ======================================================================

  /// Copia los .glb reales a la carpeta de documentos o genera las esferas
  /// de reemplazo. La vista AR no se crea hasta terminar.
  Future<void> _prepararModelos() async {
    try {
      await ServicioModelos.prepararModelos();
    } catch (e) {
      if (mounted) {
        setState(() {
          _preparandoModelos = false;
          _errorModelos = 'No se pudieron preparar los modelos 3D: $e';
        });
      }
      return;
    }
    if (mounted) setState(() => _preparandoModelos = false);
  }

  // ======================================================================
  // CREACIÓN DE LA VISTA AR
  // ======================================================================

  /// Inicia el temporizador de 5 s para habilitar la colocación asistida.
  void _iniciarTimerColocacionAsistida() {
    _timerColocar?.cancel();
    _timerColocar = Timer(const Duration(seconds: 5), () {
      if (mounted && !_escenaColocada && _planosDetectados == 0) {
        setState(() => _mostrarBotonColocar = true);
      }
    });
  }

  /// Se invoca cuando el plugin termina de crear la vista AR.
  void _alCrearVistaAr(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    _sessionManager = sessionManager;
    _objectManager = objectManager;
    _anchorManager = anchorManager;

    // Detección de planos horizontales y verticales + rejilla visible +
    // puntos de referencia + gestión de toques sobre la escena.
    sessionManager.onInitialize(
      showPlanes: true,
      handleTaps: true,
      showAnimatedGuide: false,
      showFeaturePoints: true,
    );

    // Tras 5 s sin planos detectados, mostrar el botón de colocación asistida.
    _iniciarTimerColocacionAsistida();

    // Toques sobre el plano/suelo → colocar el sistema solar.
    sessionManager.onPlaneOrPointTap = _alTocarPlano;

    // Toques sobre un nodo → mostrar su panel de información.
    objectManager.onNodeTap = _alTocarNodo;
  }

  // ======================================================================
  // COLOCACIÓN DEL SISTEMA SOLAR
  // ======================================================================

  /// Toque en una superficie (plano o punto): coloca el sistema si no está.
  Future<void> _alTocarPlano(List<ARHitTestResult> resultados) async {
    if (_escenaColocada || _preparandoModelos || _colocando) return;

    // Preferir planos; si no hay, usar puntos de característica.
    ARHitTestResult? elegido;
    for (final r in resultados) {
      if (r.type == ARHitTestResultType.plane) {
        elegido = r;
        break;
      }
    }
    elegido ??= resultados.isNotEmpty ? resultados.first : null;

    if (elegido == null) {
      _mostrarAviso(
        'No se detectó ninguna superficie ahí. Muévete un poco, apunta '
        'al suelo e inténtalo de nuevo.',
      );
      return;
    }

    await _colocarEscena(elegido.worldTransform);
  }

  /// Crea el ancla y todos los nodos del sistema solar sobre ella.
  Future<void> _colocarEscena(Matrix4 transformacion) async {
    final anchorManager = _anchorManager;
    final objectManager = _objectManager;
    if (anchorManager == null || objectManager == null || _colocando) return;

    _colocando = true;
    try {
      // 1. Ancla sobre la superficie tocada (estabiliza la escena en el mundo).
      final ancla = ARPlaneAnchor(
        transformation: transformacion,
        name: 'ancla_sistema',
      );
      final bool? anclaCreada = await anchorManager.addAnchor(ancla);
      if (anclaCreada != true) {
        _mostrarAviso('No se pudo crear el ancla en esa superficie.');
        return;
      }

      // 2. Posición base: el Sol descansa sobre la superficie.
      final Vector3 origen = transformacion.getTranslation();
      _posicionSol = Vector3(origen.x, origen.y + sol.radioEscena, origen.z);

      // 3. Crear los nodos: Sol → planetas → lunas (las lunas dependen de la
      //    posición inicial de su planeta anfitrión).
      final List<CuerpoCeleste> orden = [sol, ...planetas, ...lunas];

      for (final CuerpoCeleste cuerpo in orden) {
        final Vector3 posicion = _posicionInicial(cuerpo);
        final ARNode nodo = ARNode(
          type: NodeType.fileSystemAppFolderGLB,
          uri: cuerpo.nombreArchivo,
          name: cuerpo.id,
          position: posicion,
          scale: Vector3.all(cuerpo.escalaNodo),
        );
        final bool? creado = await objectManager.addNode(nodo);

        // La posición se guarda aunque el modelo falle: las lunas necesitan
        // la posición de su planeta para orbitar correctamente.
        _posiciones[cuerpo.id] = posicion;
        if (creado != true) {
          _mostrarAviso('No se pudo cargar el modelo de ${cuerpo.nombre}.');
          continue;
        }
        _nodos[cuerpo.id] = nodo;
      }

      // 4. Anillo decorativo de Saturno (sigue al planeta en cada tick).
      if (_posiciones.containsKey(saturno.id)) {
        final ARNode anillo = ARNode(
          type: NodeType.fileSystemAppFolderGLB,
          uri: ServicioModelos.archivoAnillo,
          name: 'anillo_saturno',
          position: _posiciones[saturno.id],
          scale: Vector3.all(saturno.escalaNodo),
        );
        if (await objectManager.addNode(anillo) == true) {
          _nodoAnillo = anillo;
        }
      }

      if (!mounted) return;
      _timerColocar?.cancel();
      setState(() {
        _ancla = ancla;
        _escenaColocada = true;
        _mostrarBotonColocar = false;
        _tiempo = 0;
        _contadorTicks = 0;
        _orbitaEnPausa = false;
      });
    } finally {
      _colocando = false;
    }
  }

  /// Posición inicial de un cuerpo (misma fórmula que la animación, t = 0).
  Vector3 _posicionInicial(CuerpoCeleste cuerpo) {
    if (cuerpo.id == sol.id) return _posicionSol;

    if (cuerpo.orbitaA == null) {
      // Planeta: sobre su órbita alrededor del Sol.
      final double angulo = cuerpo.faseInicial;
      return Vector3(
        _posicionSol.x + cuerpo.radioOrbita * math.cos(angulo),
        _posicionSol.y + cuerpo.radioEscena - sol.radioEscena,
        _posicionSol.z + cuerpo.radioOrbita * math.sin(angulo),
      );
    }

    // Luna: alrededor de la posición inicial de su planeta.
    final Vector3? padre = _posiciones[cuerpo.orbitaA];
    final double angulo = cuerpo.faseInicial;
    return Vector3(
      (padre?.x ?? 0) + cuerpo.radioOrbita * math.cos(angulo),
      padre?.y ?? 0,
      (padre?.z ?? 0) + cuerpo.radioOrbita * math.sin(angulo),
    );
  }

  // ======================================================================
  // BUCLE DE ANIMACIÓN (10 Hz)
  // ======================================================================

  /// Tick del temporizador: anima el sistema y comprueba la proximidad.
  void _tick() {
    if (!_escenaColocada) {
      // Mientras se busca superficie, consultar cada segundo si ARCore ya
      // está siguiendo algún plano para avisar al usuario.
      if (_contadorTicks % 10 == 0) {
        unawaited(_actualizarPlanosDetectados());
      }
      _contadorTicks++;
      return;
    }
    _animarEscena();
    if (_contadorTicks % 2 == 0) {
      // Cada 200 ms: comprobar la distancia cámara ↔ cuerpos.
      unawaited(_actualizarProximidad());
    }
    _contadorTicks++;
  }

  /// Consulta a ARCore cuántos planos está siguiendo ahora mismo.
  Future<void> _actualizarPlanosDetectados() async {
    final ARSessionManager? session = _sessionManager;
    if (session == null || _escenaColocada || _consultandoPlanos) return;

    _consultandoPlanos = true;
    try {
      final int planos = await session.getPlaneCount();
      if (mounted && !_escenaColocada && planos != _planosDetectados) {
        setState(() => _planosDetectados = planos);
        if (_planosDetectados > 0 && !_escenaColocada && !_instruccionesOcultas) {
          Future<void>.delayed(const Duration(seconds: 1), () {
            if (mounted && !_escenaColocada) {
              setState(() => _instruccionesOcultas = true);
            }
          });
        }
      }
    } finally {
      _consultandoPlanos = false;
    }
  }

  /// Mueve planetas y lunas por sus órbitas y los hace girar sobre su eje.
  void _animarEscena() {
    if (!_orbitaEnPausa) {
      _tiempo += 0.1;

      // Planetas: órbita alrededor del Sol (plano horizontal XZ).
      for (final CuerpoCeleste c in planetas) {
        final ARNode? nodo = _nodos[c.id];
        if (nodo == null) continue;
        final double angulo = c.faseInicial + c.velocidadOrbital * _tiempo;
        final Vector3 pos = Vector3(
          _posicionSol.x + c.radioOrbita * math.cos(angulo),
          _posicionSol.y + c.radioEscena - sol.radioEscena,
          _posicionSol.z + c.radioOrbita * math.sin(angulo),
        );
        _posiciones[c.id] = pos;
        nodo.position = pos;
      }

      // Lunas: órbita alrededor de su planeta anfitrión.
      for (final CuerpoCeleste l in lunas) {
        final ARNode? nodo = _nodos[l.id];
        final Vector3? padre = _posiciones[l.orbitaA ?? ''];
        if (nodo == null || padre == null) continue;
        final double angulo = l.faseInicial + l.velocidadOrbital * _tiempo;
        final Vector3 pos = Vector3(
          padre.x + l.radioOrbita * math.cos(angulo),
          padre.y,
          padre.z + l.radioOrbita * math.sin(angulo),
        );
        _posiciones[l.id] = pos;
        nodo.position = pos;
      }

      // Anillo de Saturno: sigue al planeta.
      final Vector3? posSaturno = _posiciones[saturno.id];
      if (_nodoAnillo != null && posSaturno != null) {
        _nodoAnillo!.position = posSaturno;
      }

      // Rotación sobre el eje de cada cuerpo. Cuando las órbitas están en
      // pausa, todo se congela (órbitas y rotaciones).
      for (final CuerpoCeleste c in cuerposCelestes) {
        if (c.id == sol.id) continue; // el Sol es uniforme, girarlo no aporta
        final ARNode? nodo = _nodos[c.id];
        if (nodo == null) continue;
        final double giro = c.velocidadRotacion * _tiempo;
        final Quaternion rotacion = c.inclinacionEje != null
            ? Quaternion.axisAngle(Vector3(1, 0, 0), c.inclinacionEje!) *
                  Quaternion.axisAngle(Vector3(0, 1, 0), giro)
            : Quaternion.axisAngle(Vector3(0, 1, 0), giro);
        nodo.rotationFromQuaternion = rotacion;
      }
    }
  }

  // ======================================================================
  // PROXIMIDAD (con histéresis)
  // ======================================================================

  /// Calcula la distancia cámara ↔ cuerpos y actualiza el panel con
  /// histéresis: se entra con [umbralEntrada] y se sale con [umbralSalida].
  Future<void> _actualizarProximidad() async {
    final ARSessionManager? session = _sessionManager;
    if (session == null) return;

    // Pose de la cámara respecto del mundo AR.
    final Matrix4? pose = await session.getCameraPose();
    if (pose == null || !mounted || !_escenaColocada) return;
    final Vector3 camara = pose.getTranslation();

    // Distancia de la cámara hasta la SUPERFICIE del cuerpo (no su centro).
    double distanciaSuperficie(String id) {
      final Vector3? posicion = _posiciones[id];
      final CuerpoCeleste? cuerpo = cuerposPorId[id];
      if (posicion == null || cuerpo == null) return double.infinity;
      return (posicion - camara).length - cuerpo.radioEscena;
    }

    // Si el cuerpo descartado ya quedó lejos, se vuelve a permitir la
    // selección por proximidad.
    if (_proximidadSilenciada &&
        _cuerpoDescartado != null &&
        distanciaSuperficie(_cuerpoDescartado!.id) > _umbralSalida) {
      _proximidadSilenciada = false;
      _cuerpoDescartado = null;
    }

    if (_cuerpoCercano != null) {
      // ¿El cuerpo seleccionado salió del umbral de salida?
      if (distanciaSuperficie(_cuerpoCercano!.id) > _umbralSalida) {
        setState(() => _cuerpoCercano = null);
      }
    } else {
      // Buscar el más cercano por debajo del umbral de entrada.
      CuerpoCeleste? masCercano;
      double mejorDistancia = double.infinity;
      for (final CuerpoCeleste c in cuerposCelestes) {
        if (_proximidadSilenciada && c.id == _cuerpoDescartado?.id) continue;
        final double d = distanciaSuperficie(c.id);
        if (d < mejorDistancia) {
          mejorDistancia = d;
          masCercano = c;
        }
      }
      if (masCercano != null && mejorDistancia < _umbralEntrada) {
        setState(() => _cuerpoCercano = masCercano);
      }
    }
  }

  // ======================================================================
  // TOQUES SOBRE NODOS
  // ======================================================================

  /// Toque sobre un nodo 3D: muestra su panel (con anti-rebotes porque el
  /// plugin puede notificar el mismo toque dos veces).
  void _alTocarNodo(List<String> nombres) {
    if (!_escenaColocada || nombres.isEmpty) return;

    final DateTime ahora = DateTime.now();
    if (_ultimoToqueNodo != null &&
        ahora.difference(_ultimoToqueNodo!) <
            const Duration(milliseconds: 350)) {
      return;
    }
    _ultimoToqueNodo = ahora;

    // El anillo de Saturno cuenta como tocar Saturno.
    final String nombre = nombres.first;
    final CuerpoCeleste? cuerpo = nombre == 'anillo_saturno'
        ? cuerposPorId[saturno.id]
        : cuerposPorId[nombre];
    if (cuerpo == null) return;

    setState(() {
      _cuerpoTocado = cuerpo;
      _proximidadSilenciada = false;
      _cuerpoDescartado = null;
    });
  }

  // ======================================================================
  // ACCIONES DEL USUARIO
  // ======================================================================

  /// Cierra el panel; ignora la proximidad del cuerpo hasta que el usuario
  /// se aleje (así el panel no reaparece al instante).
  void _cerrarPanel() {
    setState(() {
      final CuerpoCeleste? cuerpoMostrado = _cuerpoMostrado;
      _cuerpoTocado = null;
      _cuerpoCercano = null;
      if (cuerpoMostrado != null) {
        _cuerpoDescartado = cuerpoMostrado;
        _proximidadSilenciada = true;
      }
    });
  }

  /// Alterna pausa/reanudación del movimiento orbital.
  void _alternarPausa() {
    setState(() => _orbitaEnPausa = !_orbitaEnPausa);
  }

  /// Reinicia la escena: quita todos los nodos y el ancla y vuelve al estado
  /// de espera de toque para colocar el sistema de nuevo.
  Future<void> _reiniciarEscena() async {
    for (final ARNode nodo in _nodos.values) {
      _objectManager?.removeNode(nodo);
    }
    if (_nodoAnillo != null) {
      _objectManager?.removeNode(_nodoAnillo!);
    }
    if (_ancla != null) {
      _anchorManager?.removeAnchor(_ancla!);
    }

    setState(() {
      _nodos.clear();
      _posiciones.clear();
      _nodoAnillo = null;
      _ancla = null;
      _escenaColocada = false;
      _planosDetectados = 0;
      _instruccionesOcultas = false;
      _mostrarBotonColocar = false;
      _tiempo = 0;
      _contadorTicks = 0;
      _orbitaEnPausa = false;
      _cuerpoTocado = null;
      _cuerpoCercano = null;
      _cuerpoDescartado = null;
      _proximidadSilenciada = false;
    });
    _iniciarTimerColocacionAsistida();
  }

  /// Coloca el sistema solar a 1,5 m frente a la cámara sin necesitar un
  /// plano detectado (colocación asistida).
  Future<void> _colocarFrenteMi() async {
    final Matrix4? pose = await _sessionManager?.getCameraPose();
    if (pose == null) {
      _mostrarAviso(
        'Posición de cámara no disponible. Muévete e inténtalo de nuevo.',
      );
      return;
    }
    // Vector de avance: −Z en espacio de cámara, proyectado 1,5 m.
    final Vector3 camPos = pose.getTranslation();
    final Vector3 forward = -pose.getColumn(2).xyz.normalized();
    final Vector3 target = camPos + forward * 1.5;
    final Matrix4 transform = Matrix4.translation(target);
    await _colocarEscena(transform);
    if (mounted) {
      setState(() => _mostrarBotonColocar = false);
    }
  }

  /// Hoja inferior para ajustar el umbral de proximidad.
  void _abrirAjusteUmbral() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141930),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext contexto) {
        return StatefulBuilder(
          builder: (BuildContext contexto, StateSetter refrescarHoja) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Umbral de proximidad',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'El panel de información aparece al acercarte a menos de '
                    '${_umbralEntrada.toStringAsFixed(2)} m de un cuerpo y se '
                    'oculta al alejarte a más de '
                    '${_umbralSalida.toStringAsFixed(2)} m (histéresis para '
                    'evitar parpadeos).',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                  Slider(
                    value: _umbralEntrada,
                    min: 0.2,
                    max: 1.2,
                    divisions: 20,
                    label: _umbralEntrada.toStringAsFixed(2),
                    onChanged: (double valor) {
                      refrescarHoja(() => _umbralEntrada = valor);
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(contexto).pop(),
                      child: const Text('Listo'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Muestra un aviso breve sobre la vista AR.
  void _mostrarAviso(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  /// Cuerpo cuyo panel debe mostrarse (el tocado tiene prioridad).
  CuerpoCeleste? get _cuerpoMostrado => _cuerpoTocado ?? _cuerpoCercano;

  // ======================================================================
  // INTERFAZ
  // ======================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ---- Vista de realidad aumentada (cámara + escena 3D) ----
          Positioned.fill(
            child: _preparandoModelos || _errorModelos != null
                ? const SizedBox.expand()
                : ARView(
                    onARViewCreated: _alCrearVistaAr,
                    planeDetectionConfig:
                        PlaneDetectionConfig.horizontalAndVertical,
                    showPlatformType: false,
                    permissionPromptDescription:
                        'La cámara es necesaria para la experiencia de '
                        'realidad aumentada.',
                    permissionPromptButtonText: 'Conceder permiso',
                    permissionPromptParentalRestriction:
                        'El permiso de cámara está restringido por el '
                        'sistema; revisa el control parental.',
                  ),
          ),

          // ---- Capa de interfaz (segura, sin tapar la cámara) ----
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Stack(
                children: [
                  // Barra superior: volver + estado de la escena.
                  Align(
                    alignment: Alignment.topCenter,
                    child: _BarraSuperior(
                      escenaColocada: _escenaColocada,
                      planosDetectados: _planosDetectados,
                      orbitaEnPausa: _orbitaEnPausa,
                      onVolver: () => Navigator.of(context).pop(),
                    ),
                  ),

                  // Instrucciones (solo antes de colocar el sistema).
                  if (!_escenaColocada &&
                      _cuerpoMostrado == null &&
                      !_instruccionesOcultas)
                    Align(
                      alignment: Alignment.center,
                      child: _TarjetaInstrucciones(
                        planosDetectados: _planosDetectados,
                      ),
                    ),

                  // Botón de colocación asistida tras 5 s sin detectar planos.
                  if (!_escenaColocada && _mostrarBotonColocar)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 72),
                        child: FloatingActionButton.extended(
                          heroTag: 'btn_colocar_frente_mi',
                          onPressed: _colocando ? null : _colocarFrenteMi,
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text(
                            'Colocar frente a mí',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),

                  // Panel de información del cuerpo seleccionado.
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, animacion) => SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(animacion),
                        child: FadeTransition(opacity: animacion, child: child),
                      ),
                      child: _cuerpoMostrado == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              key: ValueKey(_cuerpoMostrado!.id),
                              padding: const EdgeInsets.only(bottom: 64),
                              child: PanelInformacion(
                                cuerpo: _cuerpoMostrado!,
                                onCerrar: _cerrarPanel,
                              ),
                            ),
                    ),
                  ),

                  // Controles: pausa, umbral y reinicio.
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ControlesAr(
                      orbitaEnPausa: _orbitaEnPausa,
                      escenaColocada: _escenaColocada,
                      onPausarReanudar: _alternarPausa,
                      onAjustarUmbral: _abrirAjusteUmbral,
                      onReiniciar: _reiniciarEscena,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---- Superposiciones de carga / error de modelos ----
          if (_preparandoModelos)
            const Positioned.fill(child: _SuperposicionCarga()),
          if (_errorModelos != null)
            Positioned.fill(
              child: _SuperposicionError(
                mensaje: _errorModelos!,
                onReintentar: () {
                  setState(() {
                    _errorModelos = null;
                    _preparandoModelos = true;
                  });
                  _prepararModelos();
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Barra superior: botón de volver y estado de la escena.
class _BarraSuperior extends StatelessWidget {
  const _BarraSuperior({
    required this.escenaColocada,
    required this.planosDetectados,
    required this.orbitaEnPausa,
    required this.onVolver,
  });

  final bool escenaColocada;
  final int planosDetectados;
  final bool orbitaEnPausa;
  final VoidCallback onVolver;

  @override
  Widget build(BuildContext context) {
    final String estado = !escenaColocada
        ? (planosDetectados > 0
              ? 'Superficie detectada: toca para colocar'
              : 'Buscando superficie…')
        : orbitaEnPausa
        ? 'Órbitas en pausa'
        : 'En órbita ✓';
    final Color colorEstado = !escenaColocada
        ? (planosDetectados > 0
              ? const Color(0xFF7BE495)
              : const Color(0xFFFFC56B))
        : orbitaEnPausa
        ? const Color(0xFF90A4FF)
        : const Color(0xFF7BE495);

    return Row(
      children: [
        Material(
          color: const Color(0xCC141930),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: 'Salir de la experiencia',
            onPressed: onVolver,
            icon: const Icon(Icons.arrow_back_rounded),
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xCC141930),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              estado,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colorEstado,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tarjeta con las instrucciones para colocar el sistema solar.
class _TarjetaInstrucciones extends StatelessWidget {
  const _TarjetaInstrucciones({required this.planosDetectados});

  final int planosDetectados;

  @override
  Widget build(BuildContext context) {
    // La tarjeta es solo informativa: no debe interceptar los toques, porque
    // está justo en el centro de la pantalla y el usuario toca ahí para
    // colocar el sistema solar sobre el plano detectado.
    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xE6141930),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.touch_app_rounded,
              size: 36,
              color: Color(0xFFB7A6FF),
            ),
            const SizedBox(height: 12),
            Text(
              planosDetectados > 0
                  ? '¡Superficie detectada! Toca para colocar el sistema solar'
                  : 'Toca una superficie para colocar el sistema solar',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Apunta al suelo y mueve el móvil despacio hasta que aparezca la '
              'malla de planos detectados. Después, toca donde quieras situar '
              'el Sol.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.5),
            ),
            const SizedBox(height: 8),
            const Text(
              'Consejo: usa una superficie con textura (alfombra, madera) y '
              'una habitación bien iluminada. Los cristales, espejos y paredes '
              'lisas no se detectan bien.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: Color(0xB3FFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Superposición mientras se preparan los modelos 3D.
class _SuperposicionCarga extends StatelessWidget {
  const _SuperposicionCarga();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xE6070A16),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 18),
            Text('Preparando modelos 3D…', style: TextStyle(fontSize: 15)),
          ],
        ),
      ),
    );
  }
}

/// Superposición de error al preparar los modelos, con reintento.
class _SuperposicionError extends StatelessWidget {
  const _SuperposicionError({
    required this.mensaje,
    required this.onReintentar,
  });

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xF2070A16),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: Color(0xFFFF6B6B),
              ),
              const SizedBox(height: 14),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}