import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../data/cuerpos_celestes.dart';
import '../models/cuerpo_celeste.dart';
import 'generador_glb.dart';

/// ============================================================================
/// SERVICIO DE MODELOS 3D
/// ============================================================================
/// El plugin AR carga los .glb desde la carpeta de documentos de la app
/// (`NodeType.fileSystemAppFolderGLB`), porque Sceneform necesita rutas de
/// archivo reales y los assets de Flutter no son archivos del sistema.
///
/// Este servicio, en el primer arranque de la pantalla AR:
///   1. Si existe `assets/models/<cuerpo>.glb` (modelo real), lo copia a la
///      carpeta de documentos.
///   2. Si no existe, GENERA una esfera de reemplazo con el color del cuerpo
///      para que la experiencia funcione igual sin modelos descargados.
///   3. Genera también el anillo de Saturno.
/// ============================================================================
class ServicioModelos {
  ServicioModelos._();

  /// Nombre del archivo del anillo decorativo de Saturno.
  static const String archivoAnillo = 'anillo_saturno.glb';

  /// Versión del formato de los modelos generados. Se incrementa cuando
  /// cambia [GeneradorGlb] para que las instalaciones existentes regeneren
  /// sus esferas/anillo en el siguiente arranque (en vez de quedarse con
  /// archivos antiguos guardados en documentos).
  static const String _versionModelos = '2';
  static const String _archivoVersion = '.modelos_version';

  /// Prepara (copia o genera) los modelos de todos los cuerpos celestes.
  ///
  /// Devuelve el directorio de documentos donde quedaron los archivos.
  static Future<Directory> prepararModelos() async {
    final Directory directorio = await getApplicationDocumentsDirectory();
    final bool regenerar = await _necesitaRegenerar(directorio);

    // 1. Modelos de todos los cuerpos (real si existe, si no esfera generada).
    for (final CuerpoCeleste cuerpo in cuerposCelestes) {
      await _prepararModelo(cuerpo, directorio, regenerar: regenerar);
    }

    // 2. Anillo decorativo de Saturno (siempre generado).
    final File anillo = File('${directorio.path}/$archivoAnillo');
    if (regenerar || !await anillo.exists()) {
      final Uint8List glb = GeneradorGlb.anillo(
        color: const [0.85, 0.78, 0.58],
      );
      await anillo.writeAsBytes(glb, flush: true);
    }

    // 3. Marca de versión para no regenerar en cada arranque.
    try {
      await File('${directorio.path}/$_archivoVersion')
          .writeAsString(_versionModelos, flush: true);
    } catch (_) {
      // Si no se puede escribir la marca, se regenerará la próxima vez.
    }

    return directorio;
  }

  /// true si los modelos guardados son de una versión anterior (o no hay
  /// marca de versión).
  static Future<bool> _necesitaRegenerar(Directory directorio) async {
    final File archivo = File('${directorio.path}/$_archivoVersion');
    try {
      if (!await archivo.exists()) return true;
      return (await archivo.readAsString()).trim() != _versionModelos;
    } catch (_) {
      return true;
    }
  }

  /// Prepara el modelo de un único cuerpo celeste.
  static Future<void> _prepararModelo(
    CuerpoCeleste cuerpo,
    Directory directorio, {
    required bool regenerar,
  }) async {
    final File destino = File('${directorio.path}/${cuerpo.nombreArchivo}');
    final String rutaAsset = 'assets/models/${cuerpo.nombreArchivo}';

    try {
      // ¿Existe el modelo real en assets? Si es así, copiarlo (siempre gana
      // sobre la esfera de reemplazo, por si el usuario lo añade después).
      final ByteData datos = await rootBundle.load(rutaAsset);
      await destino.writeAsBytes(
        datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
        flush: true,
      );
    } catch (_) {
      // No hay modelo real: generar la esfera de reemplazo (la primera vez o
      // cuando cambió la versión del generador).
      if (regenerar || !await destino.exists()) {
        final Uint8List glb = GeneradorGlb.esfera(
          color: [cuerpo.color.r, cuerpo.color.g, cuerpo.color.b],
          emisivo: cuerpo.esEmisivo ? 1.0 : 0.0,
        );
        await destino.writeAsBytes(glb, flush: true);
      }
    }
  }
}
