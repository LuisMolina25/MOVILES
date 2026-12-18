# Design Document — sistema-solar-ar-compatibilidad

## Overview

This document describes the technical design for the three-area compatibility expansion of the "Sistema Solar AR" Flutter/Android application:

1. **Dual mode support** — ARCore (AR mode) + interactive 3D mode without AR for incompatible devices
2. **Surface detection and assisted placement improvements** in AR mode
3. **16 KB page alignment** for Android 15/16

The goal is maximum device coverage: full AR where available, a graceful 3D-viewer fallback where it is not, and a release binary that meets Android 15/16's stricter native-library alignment rules.

---

## Architecture

### Mode selection flow

```mermaid
flowchart TD
    A[App launch → PantallaInicio] --> B{ServicioSoporteAr.comprobarArCore}
    B -- compatibleInstalado --> C[Pedir permiso de cámara]
    B -- compatibleSinInstalar --> D[Ofrecer instalación ARCore]
    B -- compatibleDesactualizado --> E[Ofrecer actualización]
    B -- noCompatible / error --> F[Mostrar snackbar\n'Modo 3D Interactivo activado'\nBotón 'Explorar en 3D']
    C -- concedido --> G[PantallaAr\nModo AR]
    C -- denegado --> H[Mostrar aviso de permiso]
    F -- presiona botón --> I[PantallaVisor3D\nModo 3D]
```

### High-level component map

```
lib/
├── main.dart                        (sin cambios)
├── screens/
│   ├── pantalla_inicio.dart         (MODIFICAR — rama 3D)
│   ├── pantalla_ar.dart             (MODIFICAR — detección mejorada)
│   └── pantalla_visor_3d.dart       (NUEVO — Modo 3D)
├── services/
│   ├── servicio_soporte_ar.dart     (sin cambios)
│   └── servicio_modelos.dart        (sin cambios)
├── data/
│   └── cuerpos_celestes.dart        (sin cambios)
├── models/
│   └── cuerpo_celeste.dart          (sin cambios)
└── widgets/
    └── panel_informacion.dart       (sin cambios)

android/
├── app/
│   ├── build.gradle.kts             (MODIFICAR — ndkVersion + packaging)
│   └── src/main/AndroidManifest.xml (MODIFICAR — camera required=false)
└── ...

pubspec.yaml                         (MODIFICAR — añadir model_viewer_plus)
```

---

## Components and Interfaces

### 1. `PantallaInicio` (modified)

`PantallaInicio` already calls `ServicioSoporteAr.comprobarArCore()`. The two new branches required are:

**Branch: `noCompatible` or `error`**

```dart
case EstadoArCore.noCompatible:
case EstadoArCore.error:
  setState(() {
    _comprobando = false;
    _modoVisor3D = true;   // new field
  });
  // Show non-modal snackbar, then enable the "Explorar en 3D" button.
```

New state fields:
- `bool _modoVisor3D = false` — drives button label and navigation target

UI changes:
- When `_modoVisor3D` is true: show a floating `SnackBar` with text *"Modo 3D Interactivo activado"* (auto-dismiss after 4 s, manually dismissible); change the main button label from *"Iniciar experiencia AR"* to *"Explorar en 3D"*; on press, navigate to `PantallaVisor3D`.
- The existing `_TarjetaEstado` card is not shown for these two states; the snackbar is the only notification.

**Camera permission gate (Requirement 2.3)**

The existing `_iniciarExperiencia()` already requests the camera permission before calling `comprobarArCore`. After confirming ARCore is available and permission is granted, it navigates to `PantallaAr`. No structural change is needed here — the existing order already satisfies Requirement 2.3.

---

### 2. `PantallaVisor3D` (new screen)

A new `StatefulWidget` at `lib/screens/pantalla_visor_3d.dart`.

**State fields:**

| Field | Type | Purpose |
|---|---|---|
| `_cuerpoActual` | `CuerpoCeleste` | Currently displayed body (default: `sol`) |
| `_rotacionY` | `double` | Current Y-axis rotation in radians |
| `_escala` | `double` | Current scale (1.0 = initial, clamped to [0.5, 3.0]) |
| `_errorCarga` | `String?` | Non-null if the GLB failed to load |

**Layout structure:**

```
Scaffold
└── Stack
    ├── Column (fills screen)
    │   ├── AppBar — title "Sistema Solar 3D", back button
    │   ├── Expanded
    │   │   └── GestureDetector (drag → rotation, pinch → scale)
    │   │       └── ModelViewer (model_viewer_plus)
    │   └── _SelectorCuerpos (horizontal scrollable chips)
    ├── if _errorCarga != null → _SuperposicionError
    └── if _cuerpoActual != null → PanelInformacion (shown at bottom)
```

**Gesture handling:**

`GestureDetector` wraps the `ModelViewer` widget. This approach works because `model_viewer_plus` renders inside a `WebView`; Flutter's gesture arena resolves horizontal/pinch gestures in favour of the outer `GestureDetector` before they reach the WebView.

- `onHorizontalDragUpdate`: `_rotacionY += delta.dx * _kFactor` (store; pass via `ModelViewer`'s `cameraOrbit` or via `src` parameter with explicit `auto-rotate-delay`). Because `ModelViewer`'s web component exposes a `camera-orbit` attribute, the Flutter wrapper can be re-built with the new orbit value each time the state changes — this is the standard pattern documented in `model_viewer_plus`.
- `onScaleUpdate`: `_escala = (_escala * event.scale).clamp(0.5, 3.0)`.

Rotation constant `_kFactor = 0.005` rad/px converts a typical swipe to roughly half a turn.

**Selector widget (`_SelectorCuerpos`):**

A horizontally scrollable `ListView` of small chips, one per entry in `cuerposCelestes`. Tapping a chip sets `_cuerpoActual`, resets `_errorCarga` to null, and shows `PanelInformacion` for that body.

**Error overlay (`_SuperposicionError`):**

Shown when `ModelViewer` fires an `onError` callback (the `model_viewer_plus` package exposes this). Displays a centred message such as *"No se pudo cargar el modelo de [nombre]. Elige otro cuerpo."*. The selector remains interactive because it sits outside the overlay stack.

**Offline operation:**

`ModelViewer` is configured with `src` pointing to a local file URI (`file://…`) provided by `ServicioModelos.prepararModelos()`, the same mechanism already used by `PantallaAr`. No network access is initiated. The `model_viewer_plus` widget does not require any special configuration to disable networking when a local file URI is used.

---

### 3. `PantallaAr` (modified)

Three targeted changes:

#### 3a. Plane detection config (Requirement 2.1)

Change `ARView`'s `planeDetectionConfig` from `PlaneDetectionConfig.horizontal` to `PlaneDetectionConfig.horizontalAndVertical`.

#### 3b. Feature points (Requirement 2.2)

Add `showFeaturePoints: true` to the existing `sessionManager.onInitialize()` call:

```dart
sessionManager.onInitialize(
  showPlanes: true,
  handleTaps: true,
  showAnimatedGuide: false,
  showFeaturePoints: true,   // ← new
);
```

#### 3c. Auto-hide instruction card (Requirement 2.5)

The `_TarjetaInstrucciones` widget is currently shown while `!_escenaColocada && _cuerpoMostrado == null`. After detecting `_planosDetectados > 0`, the card must disappear within 1 second.

New state field: `bool _instruccionesOcultas = false`.

In `_actualizarPlanosDetectados()`, after updating `_planosDetectados`:

```dart
if (_planosDetectados > 0 && !_escenaColocada && !_instruccionesOcultas) {
  Future<void>.delayed(const Duration(seconds: 1), () {
    if (mounted && !_escenaColocada) {
      setState(() => _instruccionesOcultas = true);
    }
  });
}
```

The existing `Stack` renders `_TarjetaInstrucciones` only when `!_escenaColocada && _cuerpoMostrado == null && !_instruccionesOcultas`.

#### 3d. "Colocar frente a mí" button (Requirements 2.6 – 2.8)

New state fields:

| Field | Type | Purpose |
|---|---|---|
| `_mostrarBotonColocar` | `bool` | Whether the fallback placement button is visible |
| `_timerColocar` | `Timer?` | 5-second countdown timer |

Timer is started in `_alCrearVistaAr()` after `onInitialize()` completes:

```dart
_timerColocar = Timer(const Duration(seconds: 5), () {
  if (mounted && !_escenaColocada && _planosDetectados == 0) {
    setState(() => _mostrarBotonColocar = true);
  }
});
```

The timer is cancelled in `dispose()` and also when `_escenaColocada` becomes true.

Placement handler:

```dart
Future<void> _colocarFrenteMi() async {
  final Matrix4? pose = await _sessionManager?.getCameraPose();
  if (pose == null) {
    _mostrarAviso('Posición de cámara no disponible. Muévete e inténtalo de nuevo.');
    return;
  }
  // Extract forward vector (−Z in camera space) and project 1.5 m ahead.
  final Vector3 camPos = pose.getTranslation();
  final Vector3 forward = -pose.getColumn(2).xyz.normalized();
  final Vector3 target = camPos + forward * 1.5;
  final Matrix4 transform = Matrix4.translation(target);
  await _colocarEscena(transform);
  setState(() => _mostrarBotonColocar = false);
}
```

The button appears in the existing `Stack` at `Alignment.bottomCenter`, above `ControlesAr`:

```dart
if (_mostrarBotonColocar && !_escenaColocada)
  Positioned(
    bottom: 80,
    child: FloatingActionButton.extended(
      onPressed: _colocarFrenteMi,
      label: const Text('Colocar frente a mí'),
      icon: const Icon(Icons.my_location),
      backgroundColor: const Color(0xCC141930),
      elevation: 0,
    ),
  ),
```

---

### 4. `AndroidManifest.xml` (modified)

Change the `android.hardware.camera` feature declaration from `required="true"` to `required="false"`:

```xml
<!-- Before -->
<uses-feature
    android:name="android.hardware.camera"
    android:required="true" />

<!-- After -->
<uses-feature
    android:name="android.hardware.camera"
    android:required="false" />
```

The `android.hardware.camera.ar` feature and `com.google.ar.core` meta-data are already declared with `required="false"` / `value="optional"` in the existing manifest — no change needed there.

---

### 5. `build.gradle.kts` (modified)

Two changes:

```kotlin
android {
    // Change 1: pin NDK to r28 for explicit 16 KB page-size support
    ndkVersion = "28.0.13004108"   // was: flutter.ndkVersion

    // ... existing blocks ...

    // Change 2: preserve .so alignment in APK/AAB
    packaging {
        jniLibs {
            useLegacyPackaging = false
        }
    }
}
```

The `implementation("com.google.ar:core:1.57.0")` dependency already present in the app module must not be downgraded. The local `ar_flutter_plugin` already declares `com.gorisse.thomas.sceneform:sceneform:1.24.0` — that version must not be lowered either.

---

### 6. `pubspec.yaml` (modified)

Add `model_viewer_plus` as a dependency:

```yaml
dependencies:
  # ...existing deps...

  # 3D model viewer for Modo 3D (renders .glb via WebView/SceneKit).
  # Version >=1.0.0 is compatible with Flutter 3.47.x / Dart 3.13.
  model_viewer_plus: ^1.0.0
```

---

## Data Models

No new data models are introduced. The existing `CuerpoCeleste` record and `cuerposCelestes` list are used without modification by `PantallaVisor3D`.

The only new state introduced lives inside widget `State` classes:

| Widget | New field | Type | Description |
|---|---|---|---|
| `_PantallaInicioState` | `_modoVisor3D` | `bool` | Whether 3D mode is active |
| `_PantallaVisor3DState` | `_cuerpoActual` | `CuerpoCeleste` | Currently displayed body |
| `_PantallaVisor3DState` | `_rotacionY` | `double` | Accumulated Y rotation (rad) |
| `_PantallaVisor3DState` | `_escala` | `double` | Current scale [0.5, 3.0] |
| `_PantallaVisor3DState` | `_errorCarga` | `String?` | GLB load error message |
| `_PantallaArState` | `_instruccionesOcultas` | `bool` | Whether instruction card is hidden |
| `_PantallaArState` | `_mostrarBotonColocar` | `bool` | Whether "Colocar frente a mí" is visible |
| `_PantallaArState` | `_timerColocar` | `Timer?` | 5-second fallback placement timer |

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

---

### Property 1: Rotation proportionality under horizontal drag

*For any* starting rotation value and any sequence of horizontal drag delta values, the accumulated Y-rotation after all drags must equal the initial rotation plus the sum of all deltas multiplied by the drag-to-radian conversion factor `_kFactor`, and the rotation must be retained after the gesture ends.

**Validates: Requirements 1.6**

---

### Property 2: Scale clamping under pinch gestures

*For any* initial scale in [0.5, 3.0] and any pinch scale factor (including extreme values such as 0.0001 or 10000), the resulting displayed scale must always remain within the closed interval [0.5, 3.0].

**Validates: Requirements 1.7**

---

### Property 3: Celestial body information completeness

*For any* `CuerpoCeleste` selected via the selector in `PantallaVisor3D`, the `PanelInformacion` widget rendered for that body must display the body's `nombre`, `tipo.etiqueta`, and `datoCurioso` without truncation or substitution.

**Validates: Requirements 1.9**

---

### Property 4: GLB load failure leaves selector accessible

*For any* celestial body in `cuerposCelestes` whose GLB file fails to load in `PantallaVisor3D`, the error overlay must become visible (non-empty error text) and the body-selector widget must remain present and enabled so the user can select a different body.

**Validates: Requirements 1.12**

---

### Property 5: Assisted placement from arbitrary camera pose

*For any* valid non-null camera pose (position + orientation), pressing "Colocar frente a mí" must place the scene origin at exactly 1.5 m in the camera's forward direction, set `_escenaColocada` to true, and hide the "Colocar frente a mí" button.

**Validates: Requirements 2.7**

---

## Error Handling

### Errors in `PantallaVisor3D`

| Scenario | Handling |
|---|---|
| GLB file missing or corrupt | `ModelViewer.onError` callback triggers; `_SuperposicionError` overlay is shown; selector stays active |
| `ServicioModelos.prepararModelos()` throws | Show a full-screen error with a retry button (same pattern used by `PantallaAr`) |

### Errors in `PantallaAr` (new paths)

| Scenario | Handling |
|---|---|
| `getCameraPose()` returns null | `SnackBar` shown: *"Posición de cámara no disponible. Muévete e inténtalo de nuevo."* Button remains visible for another attempt |
| Camera permission absent when `PantallaAr` builds | Navigate back to `PantallaInicio` immediately; show permission aviso |

### Configuration errors (Android build)

| Scenario | Handling |
|---|---|
| `check_elf_alignment` finds misaligned segments | Build is considered failed; the offending dependency must be updated before release |
| `useLegacyPackaging = false` causes install failure on older tools | Update Android Gradle Plugin to ≥ 8.x (already required by the project) |

---

## Testing Strategy

### Unit / widget tests

Property-based tests use **[proptest](https://pub.dev/packages/proptest)** (Dart) or, if unavailable on the target Flutter version, **[glados](https://pub.dev/packages/glados)** — both are pure-Dart PBT libraries that require no native setup and run in `flutter test`. Each property test is configured for a minimum of 100 iterations.

| Test | Type | File |
|---|---|---|
| Manifest declares `camera` with `required=false` | Smoke | `test/android_manifest_test.dart` |
| Manifest retains `camera.ar required=false` and `ar.core optional` | Smoke | `test/android_manifest_test.dart` |
| `build.gradle.kts` pins `ndkVersion = "28.0.13004108"` | Smoke | `test/build_gradle_test.dart` |
| `build.gradle.kts` contains `useLegacyPackaging = false` | Smoke | `test/build_gradle_test.dart` |
| `pubspec.yaml` declares `model_viewer_plus ^1.0.0` | Smoke | `test/pubspec_test.dart` |
| `PantallaInicio` shows snackbar when ARCore returns `noCompatible` | Example | `test/pantalla_inicio_test.dart` |
| `PantallaInicio` shows "Explorar en 3D" button and navigates to `PantallaVisor3D` | Example | `test/pantalla_inicio_test.dart` |
| `PantallaVisor3D` renders sol model on open | Example | `test/pantalla_visor_3d_test.dart` |
| **Property 1**: Rotation proportionality | **Property** | `test/pantalla_visor_3d_test.dart` |
| **Property 2**: Scale clamping | **Property** | `test/pantalla_visor_3d_test.dart` |
| **Property 3**: Celestial body information completeness | **Property** | `test/pantalla_visor_3d_test.dart` |
| **Property 4**: GLB failure keeps selector accessible | **Property** | `test/pantalla_visor_3d_test.dart` |
| `PantallaAr` builds with `PlaneDetectionConfig.horizontalAndVertical` | Smoke | `test/pantalla_ar_test.dart` |
| `PantallaAr` calls `onInitialize` with `showFeaturePoints: true` | Smoke | `test/pantalla_ar_test.dart` |
| `PantallaAr` instruction card auto-hides ≤1 s after first plane detected | Example | `test/pantalla_ar_test.dart` |
| `PantallaAr` shows "Colocar frente a mí" after 5 s with 0 planes | Example | `test/pantalla_ar_test.dart` |
| **Property 5**: Assisted placement from arbitrary camera pose | **Property** | `test/pantalla_ar_test.dart` |
| Null camera pose shows Snackbar | Example | `test/pantalla_ar_test.dart` |

### Integration tests

| Test | Description |
|---|---|
| `check_elf_alignment` on release APK `.so` files | Run NDK r28 `check_elf_alignment` on each `.so` in the release APK for arm64-v8a, armeabi-v7a, x86_64; expect zero misaligned LOAD segments |

Integration tests run in CI after a `flutter build apk --release` step and do not run on every PR — only before a Play Store submission.

### Property test configuration

Each property test must:

- Run a minimum of **100 iterations** per property.
- Include a comment tag: `// Feature: sistema-solar-ar-compatibilidad, Property N: <property text>`
- Be implemented as a single property-based test per correctness property listed above.
