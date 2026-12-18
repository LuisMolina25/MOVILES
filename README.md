# Sistema Solar AR 🌌

Aplicación móvil de **realidad aumentada** hecha con **Flutter** que muestra el
sistema solar (Sol, 8 planetas y 7 lunas) en una habitación, usando **ARCore**
en Android.

Coloca el sistema tocando una superficie, mira a los planetas orbitar el Sol,
**acércate físicamente a un cuerpo (o tócalo)** para ver su panel de datos
reales (diámetro, distancia al Sol, períodos, temperatura, lunas y un dato
curioso), pausa las órbitas y reinicia la escena cuando quieras.

---

## Características

- **Pantalla de inicio** con verificación de ARCore y permiso de cámara
  (mensajes claros en español si el dispositivo no es compatible).
- **Detección de planos horizontales** (rejilla visible) y colocación del
  sistema tocando la superficie.
- **Escala artística de habitación**: todo el sistema cabe en ~1,7 m, con
  tamaños relativos coherentes entre planetas.
- **Animación**: rotación de cada cuerpo sobre su eje (Urano "acostado") y
  órbitas lentas de planetas y lunas, con botón de pausa/reanudación.
- **Panel de información con histéresis**: aparece al acercarte a menos del
  umbral (0,5 m por defecto, configurable) y se oculta al alejarte por encima
  del umbral de salida, evitando parpadeos. Tocar un cuerpo también lo abre.
- **Modelos .glb reales** desde `assets/models/`, con **esferas de reemplazo
  generadas por código** (color por cuerpo) si el modelo no existe: la app
  funciona desde el primer arranque sin descargas.
- Botón de **reinicio de escena** y umbral de proximidad ajustable.
- Tema oscuro estilo espacial, interfaz 100 % en español.

## Requisitos

| Herramienta | Versión usada |
| ----------- | ------------- |
| Flutter     | 3.47.x (Dart 3.13) |
| Android SDK | 36 (JDK 17/21) |
| Gradle / AGP| 9.3.1 / 9.1.0 |
| Dispositivo | Android 7.0+ (API 24+) **compatible con ARCore** |

ARCore ("Servicios de Google Play para RA") se instala/actualiza desde
Google Play. Lista de dispositivos compatibles:
https://developers.google.com/ar/devices

## Instalación y ejecución

```bash
# 1. Descargar dependencias (el plugin AR va incluido en plugins/)
flutter pub get

# 2. Análisis estático y pruebas
flutter analyze
flutter test

# 3. Conectar el móvil por USB (depuración USB activada) y comprobar:
flutter devices

# 4. Ejecutar en el dispositivo
flutter run

# Opcional: compilar un APK de depuración
flutter build apk --debug
```

## Estructura del proyecto

```
lib/
  main.dart                     # Punto de entrada y tema oscuro espacial
  models/cuerpo_celeste.dart    # Modelo CuerpoCeleste + TipoCuerpo
  data/cuerpos_celestes.dart    # Datos reales (NASA/JPL) + parámetros AR
  services/
    generador_glb.dart          # Genera esferas/anillo GLB de reemplazo
    servicio_modelos.dart       # Copia .glb de assets o genera reemplazos
    servicio_soporte_ar.dart    # Comprobación de ARCore y permiso de cámara
  screens/
    pantalla_inicio.dart        # Inicio + verificación de soporte
    pantalla_ar.dart            # Escena AR, animación y proximidad
  widgets/
    panel_informacion.dart      # Panel de datos del cuerpo seleccionado
    controles_ar.dart           # Botones pausa / umbral / reiniciar
assets/models/                  # ← coloca aquí los .glb reales (ver su README)
plugins/ar_flutter_plugin/      # Plugin AR (copia local, ver nota más abajo)
android/                        # Manifiesto, MainActivity (check ARCore), gradle
```

## Modelos 3D

Descarga modelos `.glb` gratuitos de [Poly Pizza](https://poly.pizza),
[Sketchfab](https://sketchfab.com) o [Kenney](https://kenney.nl) y colócalos
en `assets/models/` con los nombres indicados en
[`assets/models/README.md`](assets/models/README.md) (`sol.glb`,
`mercurio.glb`, …).

Si falta algún modelo, la app **genera una esfera con el color del cuerpo**,
así que no es obligatorio descargar nada. Si un modelo real tiene un tamaño
raro, ajusta `factorEscalaModelo` en `lib/data/cuerpos_celestes.dart`.

## Nota sobre el plugin AR

`ar_flutter_plugin` 0.7.3 (el plugin AR de Flutter más usado) dejó de
compilar con toolchains modernos (su script de Gradle es de 2022: AGP 4.x,
sin `namespace`, con `jcenter`). Este proyecto incluye una **copia local del
paquete** en `plugins/ar_flutter_plugin/` con ajustes mínimos para que
compile con el Flutter actual:

- `android/build.gradle.kts` modernizado (AGP 9 / Gradle 9), usando el
  **Sceneform mantenido (fork de Thomas Gorisse)** en lugar del Sceneform
  original de Google (cuyos AAR comparten namespace y rompen el manifest
  merger de AGP 9). El fork conserva los mismos paquetes Java. Se usa
  **Sceneform 1.24.0** (ARCore 1.57.0 + Filament 1.72.1): sus bibliotecas
  nativas ya están alineadas a páginas de **16 KB**, como exige Android 15/16.
- Adaptaciones mínimas en el Kotlin del plugin (`AndroidARView.kt` y
  `ArModelBuilder.kt`) para la API del fork: `setSession()` en vez de
  `setupSession()`, sin `destroyAllResources()`, carga de modelos sin
  `RenderableSource` (con `file://` para rutas locales), activación del
  renderizador de planos vía `setSessionConfig` y guía animada nativa
  desactivada (el layout ya no existe en el fork). Todo señalado con
  comentarios en el código.
- La configuración de detección de planos se guarda en `AndroidARView` y se
  reaplica cuando ARCore crea la sesión (por ejemplo, al volver de instalar
  los servicios de RA). La pantalla AR consulta además cuántos planos se
  están siguiendo para avisar en cuanto se puede tocar y colocar la escena.
- `pubspec.yaml` con `permission_handler ^12.0.0` (las versiones antiguas de
  su implementación Android usan el embedding v1, eliminado en Flutter 3.35+).

El código Dart del plugin **no fue modificado**.

## Problemas comunes y soluciones

| Problema | Solución |
| -------- | -------- |
| "Dispositivo no compatible" | El móvil no está en la [lista de dispositivos ARCore](https://developers.google.com/ar/devices). Necesitas un móvil compatible. |
| "Falta instalar Servicios de Google Play para RA" | Toca *Instalar* en la app o búscalo en Google Play: **Servicios de Google Play para RA**. |
| La cámara se ve negra | Concede el permiso de cámara (ajustes de la app). Algunos MIUI/EMUI piden permiso adicional en sus propios ajustes. |
| No detecta planos | Mejora la iluminación, apunta a superficies con textura (no espejos ni mesas de cristal) y mueve el móvil despacio en círculos. |
| No coloca nada al tocar | Asegúrate de tocar **dentro de la malla de planos** detectada. Si el aviso persiste, camina un poco para que ARCore mejore el seguimiento. |
| El sistema aparece "flotando" o se mueve | Normal durante los primeros segundos mientras ARCore fija el mundo. Vuelve a colocar la escena con el botón de reinicio. |
| Modelo .glb no carga | Verifica que el archivo sea glTF 2.0 binario (.glb), que se llame exactamente como la tabla y que pese menos de ~10 MB. La app cae a la esfera de reemplazo. |
| Aviso del sistema "Compatibilidad de apps para Android / 16 KB" | Es un aviso de alineación de bibliotecas nativas. Las versiones incluidas (ARCore 1.57 y Sceneform 1.24/Filament 1.72.1) ya están alineadas a 16 KB; instala el APK recién compilado. `libflutter.so`/`libdartjni.so` también están alineados: si el aviso los marca con "Error desconocido", es un falso positivo del comprobador del fabricante y puede ignorarse con *No volver a mostrar*. |
| Error de Gradle/AGP al compilar | Usa la versión de Flutter indicada. El plugin AR incluido ya está adaptado; no actualices `android/` manualmente sin probar. |
| `flutter analyze` con avisos | Los avisos están acotados a `lib/` y `test/`; el código del plugin queda excluido del análisis (`analysis_options.yaml`). |

## Licencia

Código propio: libre para uso educativo. El plugin `ar_flutter_plugin`
incluido conserva su licencia MIT (ver `plugins/ar_flutter_plugin/LICENSE`).
Los modelos descargados de terceros pueden tener sus propias licencias
(CC-BY, etc.): revisa y atribuye si corresponde.
