# Implementation Plan: sistema-solar-ar-compatibilidad

## Overview

Implements three compatibility expansions for the "Sistema Solar AR" Flutter/Android app:
1. Dual AR + 3D interactive mode (new `PantallaVisor3D`, `PantallaInicio` changes, `pubspec.yaml`, `AndroidManifest.xml`)
2. Improved surface detection and assisted placement in AR mode (`PantallaAr` changes)
3. 16 KB page alignment for Android 15/16 (`build.gradle.kts` changes)

Each task builds on the previous steps. All test sub-tasks are optional (marked `*`) and can be skipped for a faster MVP.

---

## Tasks

- [x] 1. Update Android configuration files
  - [x] 1.1 Update `android/app/src/main/AndroidManifest.xml`
    - Change `android.hardware.camera` feature declaration to `android:required="false"`
    - Verify `android.hardware.camera.ar` and `com.google.ar.core` already use `required="false"` / `value="optional"` and leave them unchanged
    - _Requirements: 1.1, 1.2_

  - [ ]* 1.2 Write smoke tests for `AndroidManifest.xml`
    - In `test/android_manifest_test.dart`, parse the manifest XML and assert `android.hardware.camera` has `required=false`
    - Assert `android.hardware.camera.ar` has `required=false` and `com.google.ar.core` has `value=optional`
    - _Requirements: 1.1, 1.2_

  - [x] 1.3 Update `android/app/build.gradle.kts`
    - Replace `ndkVersion = flutter.ndkVersion` with `ndkVersion = "28.0.13004108"`
    - Add a `packaging { jniLibs { useLegacyPackaging = false } }` block inside the `android { }` block
    - Do not downgrade `com.google.ar:core` or `com.gorisse.thomas.sceneform:sceneform` versions
    - _Requirements: 3.1, 3.2, 3.3_

  - [ ]* 1.4 Write smoke tests for `build.gradle.kts`
    - In `test/build_gradle_test.dart`, read the file content and assert it contains the string `"28.0.13004108"`
    - Assert the file contains `useLegacyPackaging = false`
    - _Requirements: 3.1, 3.2_

- [x] 2. Add `model_viewer_plus` dependency
  - [x] 2.1 Update `pubspec.yaml`
    - Add `model_viewer_plus: ^1.0.0` under `dependencies`, after the last existing dependency
    - Run `flutter pub get` (or instruct the user to do so) to resolve the package
    - _Requirements: 1.11_

  - [ ]* 2.2 Write smoke test for `pubspec.yaml`
    - In `test/pubspec_test.dart`, parse `pubspec.yaml` and assert `model_viewer_plus` is declared with a version satisfying `^1.0.0`
    - _Requirements: 1.11_

- [x] 3. Checkpoint — Verify configuration baseline
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. Create `PantallaVisor3D` screen
  - [x] 4.1 Create `lib/screens/pantalla_visor_3d.dart` with state fields and layout skeleton
    - Declare `StatefulWidget` `PantallaVisor3D` and `_PantallaVisor3DState`
    - Add state fields: `_cuerpoActual` (`CuerpoCeleste`, default `sol`), `_rotacionY` (`double`, 0.0), `_escala` (`double`, 1.0), `_errorCarga` (`String?`, null)
    - Build `Scaffold → Stack → Column(AppBar + Expanded + _SelectorCuerpos)` layout skeleton with a placeholder where `ModelViewer` will go
    - Import `cuerpos_celestes.dart`, `cuerpo_celeste.dart`, `panel_informacion.dart`, and `servicio_modelos.dart`
    - _Requirements: 1.5, 1.8, 1.9, 1.10_

  - [x] 4.2 Integrate `ModelViewer` with gesture handling
    - Replace the `ModelViewer` placeholder with `model_viewer_plus`'s `ModelViewer` widget; set `src` to the local file URI from `ServicioModelos.prepararModelos()`
    - Wrap `ModelViewer` in a `GestureDetector`: `onHorizontalDragUpdate` accumulates `_rotacionY += delta.dx * 0.005`; `onScaleUpdate` clamps `_escala = (_escala * event.scale).clamp(0.5, 3.0)`
    - Pass `cameraOrbit` to `ModelViewer` using the current `_rotacionY` and `_escala` values, rebuilding the widget via `setState` on each gesture callback
    - Wire `ModelViewer.onError` to set `_errorCarga` via `setState`
    - _Requirements: 1.5, 1.6, 1.7, 1.12_

  - [ ]* 4.3 Write property test — Property 1: Rotation proportionality under horizontal drag
    - In `test/pantalla_visor_3d_test.dart`, use `glados` or `proptest` to generate random starting rotations and drag delta sequences
    - Assert that accumulated `_rotacionY` equals `initialRotation + sum(deltas) * 0.005` after all drags
    - Assert the rotation is retained (not reset) after the gesture ends
    - Minimum 100 iterations; tag: `// Feature: sistema-solar-ar-compatibilidad, Property 1: Rotation proportionality under horizontal drag`
    - _Requirements: 1.6_

  - [ ]* 4.4 Write property test — Property 2: Scale clamping under pinch gestures
    - In `test/pantalla_visor_3d_test.dart`, generate random initial scales in [0.5, 3.0] and random pinch scale factors (including extreme values 0.0001 and 10000)
    - Assert the resulting `_escala` is always within [0.5, 3.0]
    - Minimum 100 iterations; tag: `// Feature: sistema-solar-ar-compatibilidad, Property 2: Scale clamping under pinch gestures`
    - _Requirements: 1.7_

  - [x] 4.5 Implement `_SelectorCuerpos` and `PanelInformacion` wiring
    - Build `_SelectorCuerpos` as a horizontally scrollable `ListView` of chips, one per entry in `cuerposCelestes`
    - On chip tap: `setState(() { _cuerpoActual = selected; _errorCarga = null; })`
    - Render `PanelInformacion` in the `Stack` for `_cuerpoActual`; show `_SuperposicionError` overlay when `_errorCarga != null`
    - _Requirements: 1.8, 1.9, 1.12_

  - [ ]* 4.6 Write property test — Property 3: Celestial body information completeness
    - In `test/pantalla_visor_3d_test.dart`, for every `CuerpoCeleste` in `cuerposCelestes`, pump the `PantallaVisor3D` widget tree with that body selected
    - Assert `PanelInformacion` shows `nombre`, `tipo.etiqueta`, and `datoCurioso` without truncation
    - Minimum 100 iterations (iterate over full list × repetitions); tag: `// Feature: sistema-solar-ar-compatibilidad, Property 3: Celestial body information completeness`
    - _Requirements: 1.9_

  - [ ]* 4.7 Write property test — Property 4: GLB load failure leaves selector accessible
    - In `test/pantalla_visor_3d_test.dart`, simulate `ModelViewer.onError` for each body in `cuerposCelestes`
    - Assert `_errorCarga` is non-null and `_SuperposicionError` overlay is visible
    - Assert `_SelectorCuerpos` widget is still present and tappable after the error
    - Minimum 100 iterations; tag: `// Feature: sistema-solar-ar-compatibilidad, Property 4: GLB load failure leaves selector accessible`
    - _Requirements: 1.12_

  - [ ]* 4.8 Write example widget tests for `PantallaVisor3D`
    - In `test/pantalla_visor_3d_test.dart`, test that `PantallaVisor3D` renders the Sol model on open
    - _Requirements: 1.5_

- [x] 5. Checkpoint — Verify `PantallaVisor3D` tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 6. Modify `PantallaInicio` to support 3D mode fallback
  - [x] 6.1 Add `_modoVisor3D` state field and handle `noCompatible`/`error` branches
    - Add `bool _modoVisor3D = false` to `_PantallaInicioState`
    - In the switch/if on `EstadoArCore` result, add branches for `noCompatible` and `error`: set `_comprobando = false`, `_modoVisor3D = true`
    - Do not show `_TarjetaEstado` card for these two states
    - _Requirements: 1.3, 1.4_

  - [ ] 6.2 Show snackbar and update button for 3D mode
    - When `_modoVisor3D` is true, call `ScaffoldMessenger.of(context).showSnackBar(...)` with text "Modo 3D Interactivo activado", `duration: Duration(seconds: 4)`
    - Change the main button label from "Iniciar experiencia AR" to "Explorar en 3D" when `_modoVisor3D` is true
    - On button press when `_modoVisor3D` is true, navigate to `PantallaVisor3D` using `Navigator.push`
    - _Requirements: 1.3, 1.4_

  - [ ]* 6.3 Write example widget tests for `PantallaInicio` 3D mode
    - In `test/pantalla_inicio_test.dart`, mock `ServicioSoporteAr` to return `noCompatible`, pump `PantallaInicio`, and assert the snackbar with "Modo 3D Interactivo activado" appears
    - Assert the button label changes to "Explorar en 3D" and that tapping it navigates to `PantallaVisor3D`
    - _Requirements: 1.3, 1.4_

- [x] 7. Modify `PantallaAr` — Surface detection and feature points
  - [x] 7.1 Update `ARView` plane detection config and feature points
    - Change `planeDetectionConfig` from `PlaneDetectionConfig.horizontal` to `PlaneDetectionConfig.horizontalAndVertical` in the `ARView` widget build
    - Add `showFeaturePoints: true` to the existing `sessionManager.onInitialize()` call
    - _Requirements: 2.1, 2.2_

  - [ ]* 7.2 Write smoke tests for `PantallaAr` plane detection config
    - In `test/pantalla_ar_test.dart`, pump `PantallaAr` with a mock AR session and verify that `ARView` is configured with `PlaneDetectionConfig.horizontalAndVertical`
    - Verify `onInitialize` is called with `showFeaturePoints: true`
    - _Requirements: 2.1, 2.2_

- [x] 8. Modify `PantallaAr` — Instruction card auto-hide
  - [x] 8.1 Add `_instruccionesOcultas` state field and auto-hide logic
    - Add `bool _instruccionesOcultas = false` to `_PantallaArState`
    - In `_actualizarPlanosDetectados()`, after updating `_planosDetectados`, add: if `_planosDetectados > 0 && !_escenaColocada && !_instruccionesOcultas`, schedule a `Future.delayed(Duration(seconds: 1))` that calls `setState(() => _instruccionesOcultas = true)` only when `mounted && !_escenaColocada`
    - Update the `Stack` condition for `_TarjetaInstrucciones` to also check `!_instruccionesOcultas`
    - _Requirements: 2.5_

  - [ ]* 8.2 Write example test for instruction card auto-hide
    - In `test/pantalla_ar_test.dart`, simulate a plane detection event, advance the fake timer by 1 s, and assert `_TarjetaInstrucciones` is no longer visible
    - _Requirements: 2.5_

- [ ] 9. Modify `PantallaAr` — Assisted placement button
  - [ ] 9.1 Add `_mostrarBotonColocar`, `_timerColocar` and start the 5-second timer
    - Add state fields `bool _mostrarBotonColocar = false` and `Timer? _timerColocar`
    - In `_alCrearVistaAr()`, after `onInitialize()` completes, start `_timerColocar = Timer(Duration(seconds: 5), callback)` where the callback sets `_mostrarBotonColocar = true` only when `mounted && !_escenaColocada && _planosDetectados == 0`
    - Cancel `_timerColocar` in `dispose()` and whenever `_escenaColocada` becomes true
    - _Requirements: 2.6_

  - [x] 9.2 Implement `_colocarFrenteMi()` placement handler
    - Implement `Future<void> _colocarFrenteMi()`: call `_sessionManager?.getCameraPose()`, handle null case with a `SnackBar` ("Posición de cámara no disponible. Muévete e inténtalo de nuevo.")
    - On success, extract camera position and forward vector (`-pose.getColumn(2).xyz.normalized()`), compute `target = camPos + forward * 1.5`, build `Matrix4.translation(target)`, call `_colocarEscena(transform)`, then `setState(() => _mostrarBotonColocar = false)`
    - _Requirements: 2.7, 2.8_

  - [ ] 9.3 Add "Colocar frente a mí" `FloatingActionButton.extended` to the `Stack`
    - In the `Stack` inside `PantallaAr`, add a `Positioned(bottom: 80, ...)` containing a `FloatingActionButton.extended` with label "Colocar frente a mí", icon `Icons.my_location`, `backgroundColor: Color(0xCC141930)`, `elevation: 0`
    - Render the button only when `_mostrarBotonColocar && !_escenaColocada`
    - _Requirements: 2.6, 2.7_

  - [ ]* 9.4 Write property test — Property 5: Assisted placement from arbitrary camera pose
    - In `test/pantalla_ar_test.dart`, use a PBT library to generate random valid `Matrix4` camera poses
    - For each pose, call `_colocarFrenteMi()` and assert: scene is placed at exactly 1.5 m in the camera's forward direction; `_escenaColocada` is true; `_mostrarBotonColocar` is false
    - Minimum 100 iterations; tag: `// Feature: sistema-solar-ar-compatibilidad, Property 5: Assisted placement from arbitrary camera pose`
    - _Requirements: 2.7_

  - [ ]* 9.5 Write example tests for `PantallaAr` assisted placement
    - In `test/pantalla_ar_test.dart`, assert "Colocar frente a mí" button appears after 5 s with 0 planes detected
    - Assert that null `getCameraPose()` response triggers the expected `SnackBar`
    - Assert that after a valid pose response, the button is hidden and `_escenaColocada` is true
    - _Requirements: 2.6, 2.7, 2.8_

  - [x] 9.6 Handle camera permission guard in `PantallaAr`
    - On `PantallaAr`'s `initState` / `didChangeDependencies`, check camera permission status; if not granted, navigate back to `PantallaInicio` and show the permission aviso without constructing `ARView`
    - _Requirements: 2.3, 2.4_

- [ ] 10. Checkpoint — Verify all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 11. Final integration wiring
  - [ ] 11.1 Register `PantallaVisor3D` route and verify navigation end-to-end
    - Confirm that `Navigator.push` from `PantallaInicio` correctly constructs `PantallaVisor3D`; add the route to any named-route table if one exists
    - Verify the back-button in `PantallaVisor3D`'s `AppBar` navigates to `PantallaInicio`
    - _Requirements: 1.4, 1.8_

  - [ ]* 11.2 Write integration smoke test for navigation flow
    - In `test/pantalla_inicio_test.dart`, simulate `noCompatible`, tap "Explorar en 3D", and assert `PantallaVisor3D` is on-screen; tap back and assert `PantallaInicio` is restored
    - _Requirements: 1.4_

- [ ] 12. Final checkpoint — Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

---

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP.
- Each task references specific requirements for traceability.
- Property tests use `glados` or `proptest` (pure-Dart PBT libraries, run via `flutter test`), minimum 100 iterations each.
- Checkpoints ensure incremental validation at three natural break-points.
- The release-APK ELF alignment check (`check_elf_alignment`) is a CI-only integration step, not a coding task, so it is not listed here; it is described in the design's integration testing section.
- Do not downgrade `com.google.ar:core` or `com.gorisse.thomas.sceneform:sceneform` versions when updating `build.gradle.kts`.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.3", "2.1"] },
    { "id": 1, "tasks": ["1.2", "1.4", "2.2", "4.1"] },
    { "id": 2, "tasks": ["4.2", "7.1"] },
    { "id": 3, "tasks": ["4.3", "4.4", "4.5", "7.2", "9.1"] },
    { "id": 4, "tasks": ["4.6", "4.7", "4.8", "6.1", "8.1", "9.2"] },
    { "id": 5, "tasks": ["6.2", "8.2", "9.3", "9.6"] },
    { "id": 6, "tasks": ["6.3", "9.4", "9.5", "11.1"] },
    { "id": 7, "tasks": ["11.2"] }
  ]
}
```
