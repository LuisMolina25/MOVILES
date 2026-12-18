package com.sistemasolar.sistema_solar_ar

import android.os.Handler
import android.os.Looper
import com.google.ar.core.ArCoreApk
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Actividad principal de la aplicación.
 *
 * Además de alojar la UI de Flutter, expone un MethodChannel nativo
 * (`sistema_solar_ar/arcore`) para que la pantalla de inicio pueda
 * comprobar la compatibilidad del dispositivo con ARCore
 * ("Servicios de Google Play para RA") y solicitar su instalación.
 *
 * Códigos devueltos por [comprobarSoporte]:
 *   0  → compatible e instalado
 *   1  → compatible pero sin instalar
 *   2  → compatible pero desactualizado
 *   3  → no se pudo determinar (consulta aún pendiente o sin conexión)
 *   100 → no compatible
 */
class MainActivity : FlutterActivity() {

    private companion object {
        const val CANAL = "sistema_solar_ar/arcore"

        /** Reintentos y espera para UNKNOWN_CHECKING (la consulta es remota). */
        const val MAX_INTENTOS = 20
        const val ESPERA_MS = 250L
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CANAL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "comprobarSoporte" -> comprobarSoporte(result, 0)

                "instalarArcore" -> {
                    try {
                        // Abre el flujo de instalación de ARCore (Play Store).
                        ArCoreApk.getInstance().requestInstall(this, true)
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * `checkAvailability` puede devolver UNKNOWN_CHECKING la primera vez que
     * se consulta (la comprobación es asíncrona). Si se tratara como
     * "no compatible", un móvil válido mostraría un falso negativo. Se
     * reintenta durante unos segundos antes de rendirse.
     */
    private fun comprobarSoporte(result: MethodChannel.Result, intento: Int) {
        fun responder(codigo: Int) {
            // Si la actividad ya se cerró mientras esperábamos la respuesta,
            // no hay a quién contestar.
            if (!isFinishing && !isDestroyed) result.success(codigo)
        }

        try {
            when (ArCoreApk.getInstance().checkAvailability(this)) {
                ArCoreApk.Availability.SUPPORTED_INSTALLED -> responder(0)
                ArCoreApk.Availability.SUPPORTED_NOT_INSTALLED -> responder(1)
                ArCoreApk.Availability.SUPPORTED_APK_TOO_OLD -> responder(2)
                ArCoreApk.Availability.UNSUPPORTED_DEVICE_NOT_CAPABLE -> responder(100)
                ArCoreApk.Availability.UNKNOWN_CHECKING -> {
                    if (intento + 1 >= MAX_INTENTOS) {
                        responder(3)
                    } else {
                        Handler(Looper.getMainLooper()).postDelayed({
                            comprobarSoporte(result, intento + 1)
                        }, ESPERA_MS)
                    }
                }
                else -> responder(3)
            }
        } catch (e: Exception) {
            responder(3)
        }
    }
}
