// ============================================================================
// Build del plugin ar_flutter_plugin (copia local del paquete original 0.7.3).
//
// El script original (Groovy, AGP 4.x, sin `namespace`) no compila con las
// versiones modernas del toolchain de Flutter (AGP 9 / Kotlin 2.x / Gradle 9).
// Este archivo es una modernización mínima del build:
//   - plugins DSL en lugar de `apply plugin:`
//   - `namespace` explícito (obligatorio en AGP 8+)
//   - Sceneform mantenido (fork de Thomas Gorisse, com.gorisse.thomas.sceneform)
//     porque los AAR originales de Google (core 1.15.0 + sceneform-base 1.15.0)
//     comparten namespace y rompen el manifest merger de AGP 9. El fork
//     conserva los mismos paquetes Java (com.google.ar.sceneform.*).
//   - Sin `buildscript {}` (prohibido en subproyectos con Gradle 9)
//   - Java 17 / JVM 17, coherente con la aplicación
//
// Nota: por el cambio a Sceneform mantenido, se adaptaron 3 puntos del código
// Kotlin del plugin (ver AndroidARView.kt y ArModelBuilder.kt): setSession(),
// sin destroyAllResources() y carga de modelos sin RenderableSource.
// ============================================================================
plugins {
    id("com.android.library")
}

android {
    namespace = "io.carius.lars.ar_flutter_plugin"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // ARCore exige Android 7.0 (API 24) o superior.
        minSdk = 24
    }
}

// JVM target del código Kotlin del plugin (soporte de Kotlin integrado de AGP 9,
// igual que en el módulo de la aplicación).
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // ARCore (motor de realidad aumentada de Google para Android).
    // 1.57.0: bibliotecas nativas alineadas a páginas de 16 KB.
    implementation("com.google.ar:core:1.57.0")

    // Fork mantenido de Sceneform (Thomas Gorisse / SceneView): mismas clases
    // Java (com.google.ar.sceneform.*) que el Sceneform original, pero con
    // namespaces únicos por artefacto (exigidos por AGP 9) y compilado con
    // toolchains modernos. Sustituye a core/assets/ux 1.15.0 de Google, que
    // rompe el manifest merger en AGP 9 por namespaces duplicados.
    // 1.24.0 usa Filament 1.72.1, también alineado a 16 KB.
    implementation("com.gorisse.thomas.sceneform:sceneform:1.24.0")

    // Necesaria en tiempo de compilación para @NonNull (ArFlutterPlugin.kt).
    implementation("androidx.annotation:annotation:1.3.0")
}
