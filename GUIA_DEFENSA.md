# Guía de defensa — Sistema Solar AR (Flutter + ARCore)

> Explicación de cómo funciona el código, con las partes más importantes y las respuestas a las preguntas típicas de defensa ("¿en qué parte hiciste la ficha?", "¿en qué parte usas AR?", "¿en qué parte activas la cámara?", etc.).

---

## 1. La idea en 30 segundos

La app es una **app Flutter** que muestra un sistema solar en **realidad aumentada** sobre el mundo real:

1. `PantallaInicio` comprueba que el móvil soporte **ARCore** y pide **permiso de cámara**.
2. `PantallaAr` muestra la cámara en vivo con el widget `ARView` (plugin `ar_flutter_plugin`, que por debajo usa **ARCore + Sceneform**).
3. El usuario **toca una superficie** detectada → un *hit test* devuelve la posición 3D → se crea un **ancla** y se añaden los **nodos 3D** (Sol, planetas, lunas).
4. Un `Timer` a 10 Hz mueve los planetas en órbitas, los rota y comprueba la **distancia cámara-cuerpo**.
5. Al **acercarse** o **tocar** un cuerpo, aparece el `PanelInformacion` (la "ficha") con sus datos.
6. Si el móvil **no soporta ARCore**, entra el **Modo 3D** (`PantallaVisor3D`) con `model_viewer_plus`, sin cámara.

**Arquitectura por capas:** `models/` (datos) · `data/` (catálogo) · `services/` (lógica de negocio: modelos, soporte AR) · `screens/` (pantallas) · `widgets/` (UI reutilizable) · `plugins/` (copia local del plugin AR) · `android/` (código nativo Kotlin).

**Flujo de navegación:**

```
main.dart → SistemaSolarApp → PantallaInicio
                                  │
              ┌───────────────────┴────────────────────┐
              ▼                                        ▼
     ARCore compatible                        No compatible / error
     + permiso cámara                                  │
              ▼                                        ▼
         PantallaAr  ◄── ARView (cámara + ARCore)   PantallaVisor3D
              │             + PanelInformacion          (ModelViewer)
              │             + ControlesAr
              ▼
   _colocarEscena → ancla + nodos → Timer 10 Hz
   (_animarEscena + _actualizarProximidad)
```

---

## 2. Chuleta rápida: "¿En qué parte está…?"

| Pregunta del jurado | Archivo | Dónde exactamente |
|---|---|---|
| **¿Dónde se activa la cámara?** | `lib/screens/pantalla_ar.dart` + plugin | Widget `ARView` en `build()`, líneas **714–729**; el plugin en `ar_view.dart:80-87` crea el `AndroidView` y `AndroidARView.kt:341-472` crea la `Session` de ARCore y hace `arSceneView.resume()` |
| **¿Dónde se pide el permiso de cámara?** | `pantalla_inicio.dart`, `servicio_soporte_ar.dart`, `pantalla_ar.dart` | `_iniciarExperiencia()` línea **99** → `ServicioSoporteAr.pedirPermisoCamara()` (`servicio_soporte_ar.dart:73-79`); doble comprobación en `_verificarPermisoCamara()` (`pantalla_ar.dart:152-170`). Permiso declarado en `AndroidManifest.xml:4` |
| **¿Dónde se usa la RA?** | Todo `pantalla_ar.dart` + plugin | `ARView`, `ARSessionManager`, `ARObjectManager`, `ARAnchorManager`, `ARPlaneAnchor`, `ARNode`, `ARHitTestResult` |
| **¿Dónde se hace la ficha/panel?** | `lib/widgets/panel_informacion.dart` | Clase `PanelInformacion`, líneas **11–171**; se muestra en `pantalla_ar.dart:779-801` cuando `_cuerpoMostrado != null` |
| **¿Dónde están los datos de la ficha?** | `lib/models/cuerpo_celeste.dart` + `lib/data/cuerpos_celestes.dart` | Campos `diametro`, `periodoOrbital`, `datoCurioso`… en `cuerpo_celeste.dart:62-81`; valores en `cuerpos_celestes.dart` (Sol l.21, Mercurio l.42, etc.) |
| **¿Dónde se colocan los planetas?** | `pantalla_ar.dart` | `_alTocarPlano()` **242–264** (hit test) → `_colocarEscena()` **267–341** (ancla + nodos) |
| **¿Dónde se detectan superficies?** | `pantalla_ar.dart` + plugin | `onInitialize(showPlanes: true…)` **220–225**, `PlaneDetectionConfig.horizontalAndVertical` **719–720**, `getPlaneCount()` **397** |
| **¿Dónde se animan las órbitas?** | `pantalla_ar.dart` | `_tick()` **372–388** y `_animarEscena()` **414–467** |
| **¿Dónde se detecta que el usuario se acerca?** | `pantalla_ar.dart` | `_actualizarProximidad()` **475–522** (usa `session.getCameraPose()` línea 480) |
| **¿Dónde se detecta el toque sobre un planeta?** | `pantalla_ar.dart` | `objectManager.onNodeTap = _alTocarNodo` línea **234**; método `_alTocarNodo()` **530–553** |
| **¿Dónde se cargan los modelos 3D?** | `servicio_modelos.dart` + `generador_glb.dart` | `ServicioModelos.prepararModelos()` **41–68**; si no hay `.glb` real, `GeneradorGlb.esfera()` (`generador_glb.dart:25`) y `GeneradorGlb.anillo()` (l.148) |
| **¿Dónde se comprueba ARCore?** | `servicio_soporte_ar.dart` + `MainActivity.kt` | `comprobarArCore()` **39–55** (MethodChannel `sistema_solar_ar/arcore`) → `MainActivity.kt` **66–93** (`ArCoreApk.checkAvailability`) |
| **¿Dónde está el modo 3D alternativo?** | `pantalla_visor_3d.dart` | `ModelViewer` líneas **116–150** (`ar: false`, `cameraControls: true`) |
| **¿Dónde se pausa / reinicia / ajusta el umbral?** | `pantalla_ar.dart` + `controles_ar.dart` | `_alternarPausa()` **574**, `_reiniciarEscena()` **580**, `_abrirAjusteUmbral()` **633**; botones en `ControlesAr` |

---

## 3. Explicación detallada por partes

### 3.1. Punto de entrada y navegación

- **`lib/main.dart:6-22`**: `main()` llama a `runApp(SistemaSolarApp())`, que devuelve un `MaterialApp` con tema oscuro (`_temaEspacial()`, líneas 25–57) y `home: PantallaInicio()`.
- **`pantalla_inicio.dart:68-155`** — `_iniciarExperiencia()` es el "portero":
  1. Llama a `ServicioSoporteAr.comprobarArCore()` (línea 82).
  2. Si no es compatible o hay error → activa `_modoVisor3D = true` y abre `PantallaVisor3D`.
  3. Si es compatible → pide permiso de cámara con `pedirPermisoCamara()` (línea 99). Si lo deniegan, muestra tarjeta de error con botón "Abrir ajustes" (líneas 101–115).
  4. `switch` sobre el estado (líneas 117–154):
     - `compatibleInstalado` → navega a `PantallaAr` con `Navigator.push` (líneas 120–122).
     - `compatibleSinInstalar` → tarjeta con botón "Instalar".
     - `compatibleDesactualizado` → aviso para actualizar.
     - `noCompatible` / `error` → modo 3D.

  **Frase para la defensa:** *"La comprobación de ARCore se hace antes de pedir la cámara, para no pedir un permiso que el dispositivo no va a poder usar; si no hay ARCore, degradamos a un visor 3D interactivo en vez de dejar al usuario en una pantalla negra."*

### 3.2. Comprobación de ARCore (nativo ↔ Flutter)

- **`servicio_soporte_ar.dart:36`**: `MethodChannel('sistema_solar_ar/arcore')` es el puente entre Dart y Kotlin.
- **`comprobarArCore()` (l.39-55)** invoca `'comprobarSoporte'` y traduce el entero nativo a un `enum EstadoArCore` (`compatibleInstalado`, `compatibleSinInstalar`, `compatibleDesactualizado`, `noCompatible`, `error`). Captura `PlatformException` y `MissingPluginException`.
- **`MainActivity.kt:66-93`**: en Android consulta `ArCoreApk.getInstance().checkAvailability(this)`:
  - `SUPPORTED_INSTALLED → 0`
  - `SUPPORTED_NOT_INSTALLED → 1`
  - `SUPPORTED_APK_TOO_OLD → 2`
  - `UNSUPPORTED_DEVICE_NOT_CAPABLE → 100`
  - Si devuelve `UNKNOWN_CHECKING` (la consulta es asíncrona la primera vez), **reintenta hasta 20 veces cada 250 ms** (5 s) con `Handler.postDelayed` (líneas 79–87) para evitar falsos negativos.
  - Envuelve la respuesta en `if (!isFinishing && !isDestroyed)` para no responder si la actividad ya murió (l.70).
- **`instalarArcore`** (l.45-53) llama a `ArCoreApk.requestInstall(this, true)`.

### 3.3. ¿Dónde se activa la cámara? (la pregunta más típica)

La app **no abre la cámara manualmente** con un `CameraController`. La abre **ARCore a través del plugin**. La cadena completa es:

1. **Permiso declarado**: `android/app/src/main/AndroidManifest.xml:4` → `<uses-permission android:name="android.permission.CAMERA" />`. Además, `uses-feature` OpenGL ES 3.0 (l.8-10) y `android.hardware.camera` con `required="false"` (l.13-15) para que la app se pueda instalar en dispositivos sin cámara y caiga al modo 3D.
2. **Permiso solicitado en Dart**: `pantalla_inicio.dart:99` → `ServicioSoporteAr.pedirPermisoCamara()` → `permission_handler` (`Permission.camera.status` y `Permission.camera.request()`, `servicio_soporte_ar.dart:73-79`).
3. **Se construye la vista AR**: en `pantalla_ar.dart:715-729`, dentro de `build()`:

   ```dart
   ARView(
     onARViewCreated: _alCrearVistaAr,
     planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
     ...
   )
   ```

   Solo se construye cuando `_preparandoModelos` es `false` y no hay error (línea 715).

4. **Dentro del plugin** (`plugins/ar_flutter_plugin/lib/widgets/ar_view.dart`):
   - `initState()` (l.179-182) llama a `requestCameraPermission()` → `Permission.camera.request()`.
   - En `build()` (l.206-220), si el permiso está concedido, crea `PlatformARView(...).build(...)` → en Android un `AndroidView(viewType: 'ar_flutter_plugin', onPlatformViewCreated: ...)` (l.80-87).
   - Cuando el `AndroidView` está listo, `createManagers()` (l.40-52) instancia `ARSessionManager`, `ARObjectManager`, `ARAnchorManager` y `ARLocationManager`, y llama al callback `onARViewCreated` → que en nuestra app es `_alCrearVistaAr` (`pantalla_ar.dart:208-235`).
5. **Dentro del código nativo** (`plugins/.../android/src/main/kotlin/io/carius/lars/ar_flutter_plugin/AndroidARView.kt`):
   - `arSceneView = ArSceneView(context)` (l.341) crea la vista de Sceneform.
   - `onResume()` (l.410-472): crea `Session(activity)` de ARCore (l.421), `Config(session)` (l.430), asigna `planeFindingMode` (l.436), `session.configure(config)` (l.437), `arSceneView.session = session` (l.440) y finalmente `arSceneView.resume()` (l.472), **que es lo que enciende la cámara y empieza el seguimiento**.
6. **`_alCrearVistaAr`** (`pantalla_ar.dart:208-235`) configura la sesión:
   - `sessionManager.onInitialize(showPlanes: true, handleTaps: true, showAnimatedGuide: false, showFeaturePoints: true)` (l.220-225): muestra la **rejilla de planos**, los **puntos de características** y activa la gestión de toques.
   - `sessionManager.onPlaneOrPointTap = _alTocarPlano` (l.231).
   - `objectManager.onNodeTap = _alTocarNodo` (l.234).

**Frase para la defensa:** *"La cámara no la abro con un plugin de cámara normal, la abre ARCore cuando el `AndroidView` del plugin crea la `Session` y hace `resume()`. Antes de eso, la app pide el permiso con `permission_handler` y verifica que ARCore exista. Si el permiso no está, ni siquiera se construye el `ARView`."*

### 3.4. ¿Dónde se usa la RA? — colocación de la escena

- **`_alTocarPlano(List<ARHitTestResult> resultados)`** (`pantalla_ar.dart:242-264`):
  - Si ya hay escena, está preparando modelos o está colocando, sale (l.243).
  - **Hit test**: filtra los resultados para preferir los de tipo `ARHitTestResultType.plane` (l.246-253); si no hay, usa el primero. Si la lista está vacía, avisa al usuario (l.255-261).
  - Llama a `_colocarEscena(elegido.worldTransform)` (l.263). **El `worldTransform` es la `Matrix4` con la posición y orientación del punto tocado en el mundo real.**

- **`_colocarEscena(Matrix4 transformacion)`** (`pantalla_ar.dart:267-341`):
  1. **Ancla**: crea `ARPlaneAnchor(transformation: transformacion, name: 'ancla_sistema')` y `anchorManager.addAnchor(ancla)` (l.275-279). El ancla "pega" la escena a la superficie y ARCore la mantiene estable mientras el móvil se mueve.
  2. **Origen**: extrae la traslación con `transformacion.getTranslation()` y calcula `_posicionSol = origen + (0, sol.radioEscena, 0)` (l.286-287) para que el Sol quede apoyado sobre la superficie.
  3. **Nodos**: orden `[sol, ...planetas, ...lunas]` (l.291) para que las lunas ya tengan la posición de su planeta padre. Por cada cuerpo crea un `ARNode` (l.295-301):

     ```dart
     ARNode(
       type: NodeType.fileSystemAppFolderGLB,
       uri: cuerpo.nombreArchivo,      // p. ej. "tierra.glb"
       name: cuerpo.id,                // id para luego buscar en _nodos
       position: _posicionInicial(cuerpo),
       scale: Vector3.all(cuerpo.escalaNodo),
     )
     ```

     y lo añade con `objectManager.addNode(nodo)` (l.302). Guarda la posición en `_posiciones` aunque falle el modelo (l.306), y el nodo en `_nodos[cuerpo.id]` (l.311).
  4. **Anillo de Saturno** (l.315-326): nodo extra con `ServicioModelos.archivoAnillo`; se guarda en `_nodoAnillo` y en cada tick se le copia la posición de Saturno.
  5. `setState` final (l.328-337): `_ancla`, `_escenaColocada = true`, resetea tiempo y reanuda.

- **`_posicionInicial(cuerpo)`** (l.344-365): a `t = 0` calcula la posición orbital con `radioOrbita * cos/sin(faseInicial)` en el plano XZ; las lunas usan como centro `_posiciones[cuerpo.orbitaA]` (la posición de su planeta).
- **Colocación asistida `_colocarFrenteMi()`** (l.613-630): si pasan **5 s sin detectar planos** (`_iniciarTimerColocacionAsistida()`, l.198-205), aparece el botón "Colocar frente a mí". Pide `getCameraPose()`, obtiene `forward = -pose.getColumn(2).xyz.normalized()` (el eje **−Z** de la cámara es hacia donde mira) y coloca el ancla en `camPos + forward * 1.5` (1.5 m delante). Es un buen detalle de defensa: **se usa la pose de la cámara como transformación de respaldo cuando no hay plano**.

### 3.5. Detección de superficies y feedback

- `PlaneDetectionConfig.horizontalAndVertical` (`pantalla_ar.dart:720`) → en `AndroidARView.kt:562-566` se traduce a `Config.PlaneFindingMode.HORIZONTAL_AND_VERTICAL`.
- `_tick()` (l.372-388): mientras no hay escena, cada 10 ticks (1 s) llama a `_actualizarPlanosDetectados()` (l.391-411) → `session.getPlaneCount()` (l.397) → actualiza `_planosDetectados`, que controla la barra superior (`_BarraSuperior`, l.857-870: "Buscando superficie…" / "Superficie detectada: toca para colocar") y la tarjeta de instrucciones (l.936-942). Cuando detecta el primer plano, tras 1 s oculta las instrucciones (l.400-406).
- La tarjeta de instrucciones usa **`IgnorePointer`** (`pantalla_ar.dart:918`) para que no bloquee el toque central que coloca la escena (está justo en el centro de la pantalla).

### 3.6. Animación: órbitas y rotaciones

- **`initState()`** (l.126-134): lanza `Timer.periodic(Duration(milliseconds: 100), (_) => _tick())`, es decir **10 Hz**, y en `dispose()` lo cancela (l.137-143).
- **`_tick()`** (l.372-388):
  - Si no hay escena: consulta planos cada segundo.
  - Si hay escena: llama a `_animarEscena()` y cada 2 ticks (**200 ms**) lanza `_actualizarProximidad()`.
- **`_animarEscena()`** (l.414-467):
  - Si `!_orbitaEnPausa`, avanza `_tiempo += 0.1` (segundos simulados).
  - **Planetas** (l.419-430): `angulo = faseInicial + velocidadOrbital * _tiempo`; `pos = (sol.x + radioOrbita·cos, yFija, sol.z + radioOrbita·sin)` → órbita circular vista en planta (plano XZ; Y es "arriba" en ARCore). Actualiza `_posiciones` y `nodo.position`.
  - **Lunas** (l.433-445): mismo cálculo pero centrado en la posición actual de `_posiciones[orbitaA]` (su planeta).
  - **Anillo de Saturno** (l.448-451): copia la posición de Saturno.
  - **Rotación** (l.455-465): para cada cuerpo (menos el Sol), `giro = velocidadRotacion * _tiempo` y construye un `Quaternion`: `Quaternion.axisAngle(X, inclinacionEje) * Quaternion.axisAngle(Y, giro)`. Así Urano queda "acostado" (98° ≈ 1.71 rad, `cuerpos_celestes.dart:354`) y los demás giran sobre el eje Y.
  - **Importante**: las velocidades y radios son **artísticos** (documentado en `cuerpos_celestes.dart:8-14` y `cuerpo_celeste.dart:84-104`); no están a escala real, pero conservan orden y tamaños relativos.

*Si preguntan "¿por qué un `Timer` y no un `AnimationController`?":* porque la animación no es una animación de widget de Flutter sino que **modifica propiedades de nodos nativos de ARCore/Sceneform** (`nodo.position`, `nodo.rotationFromQuaternion`) a través de canales de plataforma; un `Timer` a 10 Hz es suficiente y barato, y además el mismo tick sirve para consultar la pose de la cámara.

### 3.7. Proximidad con histéresis (la "ficha automática")

- Umbral de entrada: `_umbralEntrada = 0.5` m (l.95). Umbral de salida: `get _umbralSalida => _umbralEntrada + 0.25` (l.98), **histéresis** para evitar que el panel parpadee cuando la cámara está justo en el borde.
- **`_actualizarProximidad()`** (l.475-522):
  - `pose = await session.getCameraPose()` (l.480) → `pose.getTranslation()` es la posición de la cámara en el mundo AR (l.482).
  - Función local `distanciaSuperficie(id)` (l.485-490): `(posicion - camara).length - cuerpo.radioEscena` → distancia desde la cámara a la **superficie** del cuerpo, no a su centro.
  - Si hay `_cuerpoCercano` y su distancia supera `_umbralSalida` → se quita (l.501-505).
  - Si no hay, recorre `cuerposCelestes` y elige el más cercano; si está por debajo de `_umbralEntrada` → `setState(_cuerpoCercano = masCercano)` (l.507-520).
  - Respeta `_proximidadSilenciada`/`_cuerpoDescartado` (l.494-499): si el usuario cerró el panel, no vuelve a salir hasta que se aleje más allá del umbral de salida.
- **`_alTocarNodo(List<String> nombres)`** (l.530-553): anti-rebote de 350 ms (el plugin a veces notifica el toque dos veces, l.533-539); traduce `'anillo_saturno'` → Saturno (l.542-546); `setState(_cuerpoTocado = cuerpo)` (l.548-552).
- **`_cuerpoMostrado`** (l.701): `_cuerpoTocado ?? _cuerpoCercano` → **el toque tiene prioridad sobre la proximidad**.
- **`_cerrarPanel()`** (l.561-571): limpia tocado y cercano, marca el cuerpo como descartado y silencia la proximidad.

### 3.8. ¿Dónde se hace la ficha? (la otra pregunta típica)

Hay que distinguir dos cosas:

1. **La ficha visual (el panel)** → **`lib/widgets/panel_informacion.dart`**.
   - `PanelInformacion` es un `StatelessWidget` con dos parámetros: `cuerpo` (`CuerpoCeleste`) y `onCerrar` (`VoidCallback`) (l.11-19).
   - Cabecera (l.48-98): punto de color del cuerpo (con brillo si `esEmisivo`), nombre, tipo (`cuerpo.tipo.etiqueta.toUpperCase()`, usa la extensión `TipoCuerpoEtiqueta` de `cuerpo_celeste.dart:7-13`) y botón de cerrar.
   - **Ficha de datos astronómicos** (comentario literal en l.101): seis `_FilaDato` con icono + etiqueta + valor → Diámetro, Distancia al Sol, Período orbital, Rotación, Temperatura y Lunas (l.102-131).
   - Dato curioso destacado (l.135-164).
   - `_FilaDato` (l.174-216) es el widget reutilizable de cada fila.
   - Tiene `SingleChildScrollView` (l.42) para que no desborde en pantallas pequeñas.

2. **Los datos de la ficha** → **`lib/models/cuerpo_celeste.dart`** (estructura) y **`lib/data/cuerpos_celestes.dart`** (contenido).
   - `CuerpoCeleste` (l.23-130) mezcla datos astronómicos reales (`diametro`, `distanciaAlSol`, `periodoOrbital`, `periodoRotacion`, `temperatura`, `lunas`, `datoCurioso`) con parámetros de la escena AR (`radioEscena`, `radioOrbita`, `velocidadOrbital`, `velocidadRotacion`, `color`, `esEmisivo`, `orbitaA`, `inclinacionEje`, `faseInicial`, `factorEscalaModelo`).
   - `cuerpos_celestes.dart` define constantes: `sol` (l.21), `mercurio` (l.42), …, `saturno` (l.313), `urano`, `neptuno`; la lista `cuerposCelestes` (l.381-398), los getters `planetas` (l.401) y `lunas` (l.405), el mapa `cuerposPorId` (l.409-411) y `lunasDe()` (l.414).
   - El `id` de cada cuerpo es también el nombre del archivo `.glb` (`nombreArchivo => '$id.glb'`, l.124) y el `name` del `ARNode`.

3. **Dónde se muestra** → `pantalla_ar.dart:779-801`, dentro del `Stack` de la UI:

   ```dart
   AnimatedSwitcher(
     duration: const Duration(milliseconds: 260),
     ...
     child: _cuerpoMostrado == null
         ? const SizedBox(width: double.infinity)
         : Padding(
             key: ValueKey(_cuerpoMostrado!.id),
             child: PanelInformacion(
               cuerpo: _cuerpoMostrado!,
               onCerrar: _cerrarPanel,
             ),
           ),
   )
   ```

   El `AnimatedSwitcher` + `SlideTransition`/`FadeTransition` hacen que el panel suba deslizándose; `ValueKey(_cuerpoMostrado!.id)` fuerza la transición cuando cambia de cuerpo.
   En el **Modo 3D** el mismo panel se reutiliza en `pantalla_visor_3d.dart:169-178`.

**Frase para la defensa:** *"La ficha es un widget aparte, `PanelInformacion`, reutilizado en AR y en el visor 3D; recibe un `CuerpoCeleste` y no sabe nada de AR. Los datos viven en el modelo `CuerpoCeleste` y el catálogo `cuerpos_celestes.dart`. La pantalla AR solo decide qué cuerpo mostrar (`_cuerpoMostrado`) ya sea por toque (`_alTocarNodo`) o por proximidad (`_actualizarProximidad`)."*

### 3.9. Modelos 3D: reales o esferas generadas

- **`servicio_modelos.dart`**:
  - `prepararModelos()` (l.41-68): obtiene `getApplicationDocumentsDirectory()` de `path_provider`. **¿Por qué la carpeta de documentos?** Porque el plugin usa `NodeType.fileSystemAppFolderGLB` y Sceneform necesita una **ruta de archivo real**; los assets de Flutter van empaquetados dentro del APK y no son accesibles como archivo normal (comentado en l.14-23).
  - Control de versión con `.modelos_version` = `'2'` (l.35-36, 72-80): si cambia el generador, se regeneran las esferas.
  - `_prepararModelo()` (l.83-110): intenta `rootBundle.load('assets/models/<id>.glb')` (l.94) y copia los bytes a documentos (l.95-98). Si no existe (catch, l.99), genera la esfera de reemplazo con `GeneradorGlb.esfera(color: ..., emisivo: ...)` y la escribe (l.102-108).
  - Anillo de Saturno: siempre generado con `GeneradorGlb.anillo(color: [0.85, 0.78, 0.58])` (l.51-57).
  - **Resultado**: la app funciona desde el primer arranque sin descargar nada, y si el usuario añade `.glb` reales a `assets/models/`, estos tienen prioridad.
- **`generador_glb.dart`** (lo más "impresionante" técnicamente):
  - Genera un archivo **GLB (glTF 2.0 binario)** en memoria, sin librerías externas.
  - `esfera()` (l.25-142): malla UV con 14 franjas × 28 tajadas (l.26-27); coordenadas esféricas `phi`/`theta` (l.36-54); **posiciones y normales coinciden** porque es una esfera unitaria centrada en el origen; índices en orden antihorario (CCW) para que las caras delanteras sean correctas (l.63-70); JSON glTF con `asset`, `scenes`, `nodes`, `meshes`, `materials`, `buffers`, `bufferViews`, `accessors` (l.73-134).
  - `anillo()` (l.148-267): 48 segmentos, radio interno 1.35 y externo 2.05, en el plano XZ, normales hacia +Y.
  - `_material()` (l.270-279): PBR con `baseColorFactor`, `metallicFactor: 0.05`, `roughnessFactor: 0.95` y `emissiveFactor` (el Sol usa emisivo 1.0).
  - `_ensamblarGlb()` (l.282-333): cabecera de 12 bytes con magia `0x46546C67` ("glTF"), versión 2 y longitud total (l.310-313); chunk JSON con tipo `0x4E4F534A` ("JSON") y relleno con espacios hasta múltiplo de 4 (l.284-291, 315-322); chunk BIN con tipo `0x004E4942` ("BIN\0") y relleno con ceros (l.293-301, 324-330). Todo en **little endian** con `ByteData`.

### 3.10. Controles de la escena

- **`ControlesAr`** (`widgets/controles_ar.dart`): fila de 3 botones circulares → pausa/reanudar (deshabilitado si no hay escena), ajustar umbral (siempre activo) y reiniciar (deshabilitado si no hay escena) (l.36-55). Recibe callbacks (`onPausarReanudar`, `onAjustarUmbral`, `onReiniciar`) para no conocer la lógica.
- **`_alternarPausa()`** (`pantalla_ar.dart:574-576`): solo invierte `_orbitaEnPausa`; `_animarEscena()` no avanza `_tiempo` ni actualiza posiciones/rotaciones cuando está en pausa (l.415).
- **`_abrirAjusteUmbral()`** (l.633-690): `showModalBottomSheet` con `StatefulBuilder` y un `Slider` de 0.2 a 1.2 m con 20 divisiones (l.666-675) que actualiza `_umbralEntrada`; el texto explica la histéresis.
- **`_reiniciarEscena()`** (l.580-609): recorre `_nodos.values` y llama a `_objectManager.removeNode`, quita el anillo y el ancla (`removeAnchor`), resetea todo el estado en `setState` y relanza el timer de colocación asistida.

### 3.11. Modo 3D (fallback sin ARCore)

- `pantalla_visor_3d.dart`: en `initState` llama a `ServicioModelos.prepararModelos()` (l.50-67) para tener los mismos `.glb`.
- Genera la URI local `file://<documentos>/<id>.glb` (l.70-73).
- `ModelViewer` (l.116-150) de `model_viewer_plus`: `ar: false`, `cameraControls: true`, `disablePan: true`, `autoRotate: true`, `cameraOrbit: '0deg 75deg auto'`; usa un `JavascriptChannel` `ModelErrorChannel` y `relatedJs` para escuchar el evento `error` del modelo y mostrar una superposición de error (l.127-149, 162-166).
- Selector horizontal `_SelectorCuerpos` (l.200-239) con `ActionChip` para cambiar de cuerpo; reutiliza `PanelInformacion` (l.169-178).

---

## 4. Preguntas "de defensa" con respuesta corta

| Pregunta | Respuesta |
|---|---|
| **¿Qué es un hit test?** | Es la consulta que hace ARCore desde un punto 2D de la pantalla (el toque) para encontrar qué plano o punto del mundo real hay en esa dirección. El plugin lo hace y entrega `List<ARHitTestResult>` con `type` y `worldTransform`. Nosotros filtramos los de tipo `plane` en `_alTocarPlano` (`pantalla_ar.dart:246-253`). |
| **¿Para qué sirve el ancla?** | Para que la escena quede fijada al mundo real. ARCore actualiza la pose del ancla conforme el móvil se mueve; los nodos hijos se mantienen estables. Sin ancla, el sistema se "deslizaría". |
| **¿Qué es un `ARNode`?** | La representación de un objeto 3D (malla + material + transformación) dentro de la escena AR. Su `name` es el `id` del cuerpo para poder buscarlo luego en `_nodos` y `cuerposPorId`. |
| **¿Qué es la `Matrix4` / `worldTransform`?** | Una matriz de transformación 4×4 que contiene posición, rotación y escala en el espacio del mundo AR. `getTranslation()` extrae solo la posición. |
| **¿Por qué usas cuaterniones para rotar?** | Porque evitan el *gimbal lock* y son lo que espera Sceneform (`nodo.rotationFromQuaternion`). Se combina la inclinación del eje (X) con el giro (Y). |
| **¿Qué significa "histéresis"?** | Tener dos umbrales distintos: entras a 0.5 m y sales a 0.75 m. Evita que el panel aparezca y desaparezca cada vez que la distancia oscila en el borde. |
| **¿Por qué mides la distancia a la superficie y no al centro?** | Porque un planeta grande (Júpiter) tiene un radio de escena grande; medir al centro haría que el panel saliera antes de "tocar" visualmente el planeta. Se resta `radioEscena` (`pantalla_ar.dart:489`). |
| **¿Por qué 10 Hz y no 60 FPS?** | La animación orbital es lenta y no necesita 60 actualizaciones por segundo; 10 Hz reduce llamadas al canal de plataforma y consumo de batería. La proximidad se comprueba a 5 Hz (cada 2 ticks). |
| **¿Por qué los planetas no están a escala?** | Porque el sistema real no cabría en una habitación. Se usa una escala artística de ~1.7 m de ancho documentada en `cuerpos_celestes.dart:8-14`; los radios y velocidades conservan el orden y la proporción relativa. |
| **¿Por qué el plugin está dentro de `plugins/`?** | Porque `ar_flutter_plugin` 0.7.3 ya no compila con AGP/Gradle modernos. Se incluyó una copia local con el `build.gradle.kts` modernizado y cambios mínimos en Kotlin para usar el fork mantenido de Sceneform; el código Dart del plugin no se tocó (ver `README.md:100-128`). |
| **¿Por qué el `pubspec` usa `permission_handler ^12`?** | Porque versiones anteriores de su implementación Android usan el embedding v1, eliminado en Flutter 3.35+, y rompen el APK. |
| **¿Qué pasa si no hay cámara o ARCore?** | `PantallaInicio` lo detecta (`comprobarArCore`) y abre `PantallaVisor3D` con `model_viewer_plus`; el manifiesto declara la cámara como no obligatoria y ARCore como `optional`. |
| **¿Por qué se copian los `.glb` a documentos?** | Porque Sceneform necesita rutas de archivo reales y los assets de Flutter están dentro del APK. `ServicioModelos` copia el asset a la carpeta de documentos o genera una esfera GLB si no existe. |
| **¿Cómo se cierra/libera la cámara al salir?** | En `PantallaAr.dispose()` (`pantalla_ar.dart:137-143`) se cancelan los timers y se llama a `_sessionManager?.dispose()`, y el plugin destruye la sesión AR nativa. |
| **¿Por qué `AnimatedSwitcher` para el panel?** | Para animar la entrada/salida con `SlideTransition` + `FadeTransition`; la `ValueKey` por id hace que al cambiar de cuerpo se dispare la transición. |
| **¿Por qué `IgnorePointer` en las instrucciones?** | Porque la tarjeta está en el centro de la pantalla, justo donde el usuario toca para colocar la escena; sin `IgnorePointer` se comería el toque. |
| **¿Qué hace `_colocando`?** | Evita que dos toques rápidos mientras se cargan los modelos creen dos escenas (`pantalla_ar.dart:64, 243, 270, 272, 339`). |
| **¿Qué hace `unawaited`?** | Ejecuta una `Future` sin esperar su resultado (fire-and-forget) para no bloquear el tick; se usa en `_actualizarPlanosDetectados()` y `_actualizarProximidad()`. |
| **¿Por qué `mounted` en los `setState`?** | Porque las operaciones son asíncronas y la pantalla podría haberse cerrado mientras se esperaba (permisos, carga de modelos, pose de cámara); sin `mounted` lanzaría un error. |

---

## 5. Demo sugerida para la defensa (orden de archivos)

1. `lib/main.dart` → punto de entrada.
2. `lib/screens/pantalla_inicio.dart` → comprobación ARCore y permiso.
3. `lib/services/servicio_soporte_ar.dart` + `MainActivity.kt` → MethodChannel nativo.
4. `lib/screens/pantalla_ar.dart`:
   - `build()` → `ARView` (cámara) y `PanelInformacion` en el `Stack`.
   - `_alCrearVistaAr()` → `onInitialize` + callbacks de toque.
   - `_alTocarPlano()` + `_colocarEscena()` → hit test, ancla y nodos.
   - `_animarEscena()` → órbitas y rotaciones.
   - `_actualizarProximidad()` + `_alTocarNodo()` → quién dispara la ficha.
5. `lib/widgets/panel_informacion.dart` → la ficha en sí.
6. `lib/models/cuerpo_celeste.dart` + `lib/data/cuerpos_celestes.dart` → los datos.
7. `lib/services/servicio_modelos.dart` + `generador_glb.dart` → modelos `.glb` y esferas generadas.
8. `lib/screens/pantalla_visor_3d.dart` → fallback sin ARCore.

---

## 6. Frase de cierre para la defensa

> "El proyecto separa datos, servicios y UI. La ficha es un widget tonto (`PanelInformacion`) que recibe un `CuerpoCeleste`; toda la lógica de a qué cuerpo mostrar vive en `PantallaAr`, donde se combinan dos fuentes: el toque sobre un nodo (`onNodeTap` → `_alTocarNodo`) y la proximidad de la cámara (`getCameraPose` → `_actualizarProximidad` con histéresis). La parte de AR se apoya en ARCore a través de un plugin local: la cámara la enciende ARCore cuando se crea la `ArSceneView` y se hace `resume()`; nosotros solo pedimos el permiso, esperamos al hit test sobre un plano, creamos un `ARPlaneAnchor` y colgamos de él los `ARNode` con los modelos `.glb`. Si el móvil no soporta ARCore, la app no falla: cambia a un visor 3D táctil con los mismos modelos."
