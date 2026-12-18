# Requirements Document

## Introduction

Esta feature añade compatibilidad ampliada a la aplicación "Sistema Solar AR" (Flutter / Android) en tres áreas: soporte dual ARCore + modo 3D interactivo sin AR para dispositivos incompatibles; corrección de la detección de superficies y colocación asistida en modo AR; y alineación de páginas de 16 KB requerida por Android 15/16.

El objetivo es que la app sea instalable y usable en el mayor número posible de dispositivos Android, con una experiencia degradada pero útil cuando ARCore no está disponible, y con un modo AR más robusto y fiable cuando sí lo está.

## Glossary

- **App**: la aplicación Flutter "Sistema Solar AR".
- **AndroidManifest**: el archivo `android/app/src/main/AndroidManifest.xml` del proyecto.
- **ARCore**: motor de realidad aumentada de Google ("Servicios de Google Play para RA"), versión mínima 1.57.0.
- **ARView**: el widget del plugin `ar_flutter_plugin` que renderiza la cámara con la escena AR.
- **EstadoArCore**: enumeración Dart que representa el resultado de la comprobación de compatibilidad con ARCore (`compatibleInstalado`, `compatibleSinInstalar`, `compatibleDesactualizado`, `noCompatible`, `error`).
- **GestorAr**: conjunto de managers del plugin AR (`ARSessionManager`, `ARObjectManager`, `ARAnchorManager`).
- **ModoAr**: modo de uso de la app en el que la cámara y ARCore están activos y la escena se coloca sobre superficies reales.
- **Modo3D**: modo de uso de la app sin cámara ni ARCore, que muestra los modelos `.glb` en un visor 3D interactivo.
- **NDK**: Android Native Development Kit, herramienta de compilación de código nativo C/C++.
- **PantallaInicio**: widget Flutter `PantallaInicio` definido en `lib/screens/pantalla_inicio.dart`.
- **PantallaAr**: widget Flutter `PantallaAr` definido en `lib/screens/pantalla_ar.dart`.
- **PantallaVisor3D**: nueva pantalla Flutter que implementa el Modo3D.
- **PanelInformacion**: widget Flutter que muestra los datos de un cuerpo celeste.
- **ServicioModelos**: clase `ServicioModelos` en `lib/services/servicio_modelos.dart`, encargada de preparar y proveer rutas a los archivos `.glb`.
- **ServicioSoporteAr**: clase `ServicioSoporteAr` en `lib/services/servicio_soporte_ar.dart`, encargada de comprobar la disponibilidad de ARCore y el permiso de cámara.
- **build.gradle.kts**: el archivo `android/app/build.gradle.kts` del módulo de la aplicación.
- **jniLibs**: carpeta de bibliotecas nativas (`.so`) empaquetadas en el APK/AAB.
- **16 KB page alignment**: requisito de Android 15/16 que exige que las bibliotecas nativas `.so` estén alineadas a páginas de 16 KB.
- **model_viewer_plus**: paquete pub.dev que renderiza modelos `.glb`/`.gltf` en Flutter usando WebView/SceneKit.

---

## Requirements

### Requisito 1: Soporte dual — Modo AR y Modo 3D Interactivo sin AR

**User Story:** Como usuario cuyo dispositivo no es compatible con ARCore, quiero poder explorar el sistema solar en un visor 3D interactivo, para que la app me sea útil aunque no tenga capacidades de realidad aumentada.

#### Criterios de Aceptación

1. THE AndroidManifest SHALL declarar `android.hardware.camera` con `android:required="false"` para que la app sea instalable en dispositivos sin cámara AR pero con cámara convencional, o sin cámara.

2. THE AndroidManifest SHALL mantener `android.hardware.camera.ar` con `android:required="false"` y `com.google.ar.core` con `android:value="optional"` para que la app pueda instalarse en dispositivos sin ARCore.

3. WHEN `ServicioSoporteAr.comprobarArCore()` retorna `EstadoArCore.noCompatible` o `EstadoArCore.error`, THE PantallaInicio SHALL mostrar un banner o snackbar no modal con el texto "Modo 3D Interactivo activado" que no bloquee la navegación, sea descartable por el usuario o se auto-oculte tras 4 segundos, y no deshabilite ningún elemento interactivo de la pantalla.

4. WHEN `ServicioSoporteAr.comprobarArCore()` retorna `EstadoArCore.noCompatible` o `EstadoArCore.error`, THE PantallaInicio SHALL habilitar el botón principal con el texto "Explorar en 3D" y navegar a `PantallaVisor3D` al presionarlo.

5. WHEN `PantallaVisor3D` es abierta, THE PantallaVisor3D SHALL cargar y renderizar el primer cuerpo celeste de la lista (el Sol) mediante el paquete `model_viewer_plus` en un plazo máximo de 5 segundos usando los archivos `.glb` provistos por `ServicioModelos`.

6. WHEN el usuario arrastra un dedo horizontalmente sobre la vista 3D de `PantallaVisor3D`, THE PantallaVisor3D SHALL rotar el modelo alrededor del eje Y en proporción al desplazamiento horizontal, y mantener la rotación alcanzada al soltar el dedo.

7. WHEN el usuario realiza un gesto de pellizco (dos dedos) sobre la vista 3D de `PantallaVisor3D`, THE PantallaVisor3D SHALL escalar el modelo con un zoom mínimo de 0.5× y máximo de 3× respecto al tamaño inicial, proporcional al desplazamiento de los dedos.

8. WHEN `PantallaVisor3D` es abierta, THE PantallaVisor3D SHALL mostrar un selector de cuerpos celestes que permita al usuario cambiar el modelo visible en la vista 3D.

9. WHEN el usuario selecciona un cuerpo celeste en el selector de `PantallaVisor3D`, THE PantallaVisor3D SHALL mostrar el `PanelInformacion` con los datos del cuerpo seleccionado.

10. THE PantallaVisor3D SHALL funcionar sin requerir permiso de cámara, sin giroscopio y sin conexión a Internet.

11. THE App SHALL declarar `model_viewer_plus` versión `>=1.0.0` como dependencia en `pubspec.yaml` con compatibilidad con Flutter 3.47.x / Dart 3.13.

12. IF un archivo `.glb` no puede cargarse en `PantallaVisor3D`, THEN THE PantallaVisor3D SHALL mostrar un mensaje de error visible en la vista 3D y mantener el selector de cuerpos celestes accesible para que el usuario pueda elegir otro cuerpo.

---

### Requisito 2: Corrección de detección de superficies y colocación asistida en modo AR

**User Story:** Como usuario en modo AR, quiero que la app detecte superficies con mayor rapidez y me ofrezca una alternativa cuando no detecta ningún plano, para poder colocar el sistema solar sin frustración.

#### Criterios de Aceptación

1. THE PantallaAr SHALL configurar `ARView` con `planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical` para que ARCore detecte tanto planos horizontales (suelos, mesas) como verticales (paredes).

2. THE PantallaAr SHALL pasar `showFeaturePoints: true` en la llamada a `sessionManager.onInitialize()` para que ARCore muestre visualmente los puntos de característica mientras escanea el entorno.

3. THE PantallaInicio SHALL obtener y verificar el permiso de cámara antes de navegar a `PantallaAr`, de forma que cuando `ARView` se construye el permiso ya esté concedido y no se produzca una segunda solicitud redundante desde el widget nativo.

4. IF `PantallaAr` se construye y el permiso de cámara no está concedido, THEN THE PantallaAr SHALL navegar de vuelta a `PantallaInicio` y mostrar el aviso de permiso de cámara sin abrir `ARView`.

5. WHEN `_planosDetectados` es mayor que 0 y `_escenaColocada` es false, THE PantallaAr SHALL ocultar automáticamente la tarjeta central de instrucciones (`_TarjetaInstrucciones`) en un plazo máximo de 1 segundo tras la detección, para liberar la vista al usuario.

6. WHEN han transcurrido 5 segundos desde que `sessionManager.onInitialize()` completa y `_planosDetectados` sigue siendo 0, THE PantallaAr SHALL mostrar un botón flotante con el texto "Colocar frente a mí" sin etiqueta adicional ni borde visible, posicionado en la parte inferior de la pantalla.

7. WHEN el usuario presiona el botón "Colocar frente a mí", THE PantallaAr SHALL obtener la pose actual de la cámara mediante `sessionManager.getCameraPose()`, colocar el sistema solar a 1.5 m en la dirección de visión de la cámara sin requerir un plano detectado, establecer `_escenaColocada` a true y ocultar el botón "Colocar frente a mí".

8. IF `sessionManager.getCameraPose()` retorna null al intentar la colocación asistida, THEN THE PantallaAr SHALL mostrar un Snackbar que comunique al usuario que la posición de la cámara no está disponible y que debe moverse e intentarlo de nuevo.

---

### Requisito 3: Alineación de páginas de 16 KB para Android 15/16

**User Story:** Como desarrollador que publica en Google Play, quiero que el APK/AAB cumpla el requisito de alineación de páginas de 16 KB de Android 15/16, para que la app sea instalable y funcional en dispositivos con kernel de 16 KB.

#### Criterios de Aceptación

1. THE build.gradle.kts SHALL fijar `ndkVersion` al valor literal `"28.0.13004108"` (NDK r28) en lugar de `flutter.ndkVersion`, para garantizar que la compilación usa un NDK con soporte explícito de páginas de 16 KB.

2. THE build.gradle.kts SHALL incluir un bloque `packaging { jniLibs { useLegacyPackaging = false } }` para que las bibliotecas nativas `.so` se almacenen sin recompresión en el APK/AAB, preservando la alineación de 16 KB de los artefactos de ARCore 1.57.0 y Sceneform 1.24.0.

3. THE build.gradle.kts del plugin `ar_flutter_plugin` SHALL mantener `com.google.ar:core:1.57.0` y `com.gorisse.thomas.sceneform:sceneform:1.24.0` como dependencias sin degradar la versión, ya que estas versiones incluyen bibliotecas nativas alineadas a 16 KB.

4. WHEN se genera un APK/AAB de release con los cambios anteriores, THE App SHALL incluir únicamente bibliotecas nativas `.so` para las ABIs arm64-v8a, armeabi-v7a y x86_64 donde la herramienta `check_elf_alignment` del NDK r28 reporte cero segmentos LOAD desalineados por cada archivo `.so`.

5. IF la herramienta `check_elf_alignment` detecta algún segmento LOAD desalineado en cualquier `.so` del APK/AAB de release, THEN la verificación SHALL considerarse fallida y el problema SHALL resolverse actualizando la dependencia afectada a una versión con alineación de 16 KB antes de publicar.
