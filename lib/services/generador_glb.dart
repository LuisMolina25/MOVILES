import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// ============================================================================
/// GENERADOR DE MODELOS GLB (glTF 2.0 binario)
/// ============================================================================
/// Genera en memoria modelos .glb muy simples (una esfera unitaria o un anillo
/// plano) que se usan como reemplazo cuando el modelo real del cuerpo celeste
/// no está en `assets/models/`. Así la app funciona desde el primer arranque
/// sin depender de descargas externas.
///
/// Un archivo GLB se compone de:
///   1. Cabecera de 12 bytes (magia "glTF", versión 2 y longitud total).
///   2. Chunk JSON (declara mallas, materiales, accesores...).
///   3. Chunk BIN (vértices e índices en binario).
/// ============================================================================
class GeneradorGlb {
  GeneradorGlb._();

  /// Genera un GLB con una esfera de radio 1 m, coloreada.
  ///
  /// [color] es el color base en RGB con componentes 0..1.
  /// [emisivo] (0..1) controla la emisión de luz propia (el Sol usa 1).
  static Uint8List esfera({required List<double> color, double emisivo = 0.0}) {
    const int franjas = 14; // "anillos" de latitud
    const int tajadas = 28; // segmentos de longitud

    final int numVertices = (franjas + 1) * (tajadas + 1);
    final int numIndices = franjas * tajadas * 6;

    final Float32List posiciones = Float32List(numVertices * 3);
    final Float32List normales = Float32List(numVertices * 3);

    int v = 0;
    for (int i = 0; i <= franjas; i++) {
      final double phi = math.pi * i / franjas; // 0..π
      final double sinPhi = math.sin(phi);
      final double cosPhi = math.cos(phi);
      for (int j = 0; j <= tajadas; j++) {
        final double theta = 2 * math.pi * j / tajadas;
        final double x = sinPhi * math.cos(theta);
        final double y = cosPhi;
        final double z = sinPhi * math.sin(theta);
        // Posición y normal coinciden (esfera unitaria centrada en el origen).
        posiciones[v * 3] = x;
        posiciones[v * 3 + 1] = y;
        posiciones[v * 3 + 2] = z;
        normales[v * 3] = x;
        normales[v * 3 + 1] = y;
        normales[v * 3 + 2] = z;
        v++;
      }
    }

    final Uint16List indices = Uint16List(numIndices);
    int t = 0;
    for (int i = 0; i < franjas; i++) {
      for (int j = 0; j < tajadas; j++) {
        final int a = i * (tajadas + 1) + j;
        final int b = a + tajadas + 1;
        // Orden antihorario visto desde fuera (las caras delanteras de glTF
        // son CCW), para que la iluminación de las esferas sea correcta.
        indices[t++] = a;
        indices[t++] = a + 1;
        indices[t++] = b;
        indices[t++] = a + 1;
        indices[t++] = b + 1;
        indices[t++] = b;
      }
    }

    final json = {
      'asset': {'version': '2.0', 'generator': 'sistema_solar_ar'},
      'scene': 0,
      'scenes': [
        {
          'nodes': [0],
        },
      ],
      'nodes': [
        {'mesh': 0, 'name': 'esfera'},
      ],
      'meshes': [
        {
          'primitives': [
            {
              'attributes': {'POSITION': 0, 'NORMAL': 1},
              'indices': 2,
              'material': 0,
            },
          ],
        },
      ],
      'materials': [_material(color, emisivo)],
      'buffers': [
        {'byteLength': numVertices * 24 + numIndices * 2},
      ],
      'bufferViews': [
        {'buffer': 0, 'byteOffset': 0, 'byteLength': numVertices * 12},
        {
          'buffer': 0,
          'byteOffset': numVertices * 12,
          'byteLength': numVertices * 12,
        },
        {
          'buffer': 0,
          'byteOffset': numVertices * 24,
          'byteLength': numIndices * 2,
        },
      ],
      'accessors': [
        {
          'bufferView': 0,
          'componentType': 5126, // float
          'count': numVertices,
          'type': 'VEC3',
          'min': [-1.0, -1.0, -1.0],
          'max': [1.0, 1.0, 1.0],
        },
        {
          'bufferView': 1,
          'componentType': 5126,
          'count': numVertices,
          'type': 'VEC3',
        },
        {
          'bufferView': 2,
          'componentType': 5123, // unsigned short
          'count': numIndices,
          'type': 'SCALAR',
        },
      ],
    };

    // Empaqueta posiciones + normales + índices en un único buffer binario.
    final bin = BytesBuilder(copy: false)
      ..add(posiciones.buffer.asUint8List())
      ..add(normales.buffer.asUint8List())
      ..add(indices.buffer.asUint8List());
    return _ensamblarGlb(json, bin.toBytes());
  }

  /// Genera un GLB con un anillo plano (para Saturno).
  ///
  /// [radioInterno] y [radioExterno] en unidades de la escena: se escalan
  /// junto con el nodo del planeta. El anillo vive en el plano XZ (horizontal).
  static Uint8List anillo({
    required List<double> color,
    double radioInterno = 1.35,
    double radioExterno = 2.05,
  }) {
    const int segmentos = 48;
    final int numVertices = (segmentos + 1) * 2;
    final int numIndices = segmentos * 6;

    final Float32List posiciones = Float32List(numVertices * 3);
    final Float32List normales = Float32List(numVertices * 3);

    int v = 0;
    for (int i = 0; i <= segmentos; i++) {
      final double theta = 2 * math.pi * i / segmentos;
      final double c = math.cos(theta);
      final double s = math.sin(theta);
      // Vértice interior.
      posiciones[v * 3] = radioInterno * c;
      posiciones[v * 3 + 1] = 0;
      posiciones[v * 3 + 2] = radioInterno * s;
      normales[v * 3] = 0;
      normales[v * 3 + 1] = 1;
      normales[v * 3 + 2] = 0;
      v++;
      // Vértice exterior.
      posiciones[v * 3] = radioExterno * c;
      posiciones[v * 3 + 1] = 0;
      posiciones[v * 3 + 2] = radioExterno * s;
      normales[v * 3] = 0;
      normales[v * 3 + 1] = 1;
      normales[v * 3 + 2] = 0;
      v++;
    }

    final Uint16List indices = Uint16List(numIndices);
    int t = 0;
    for (int i = 0; i < segmentos; i++) {
      final int a = i * 2;
      final int b = a + 1;
      final int c = a + 2;
      final int d = a + 3;
      // CCW visto desde arriba (+Y), igual que la normal del anillo.
      indices[t++] = a;
      indices[t++] = c;
      indices[t++] = d;
      indices[t++] = a;
      indices[t++] = d;
      indices[t++] = b;
    }

    final json = {
      'asset': {'version': '2.0', 'generator': 'sistema_solar_ar'},
      'scene': 0,
      'scenes': [
        {
          'nodes': [0],
        },
      ],
      'nodes': [
        {'mesh': 0, 'name': 'anillo'},
      ],
      'meshes': [
        {
          'primitives': [
            {
              'attributes': {'POSITION': 0, 'NORMAL': 1},
              'indices': 2,
              'material': 0,
            },
          ],
        },
      ],
      'materials': [_material(color, 0.0)],
      'buffers': [
        {'byteLength': numVertices * 24 + numIndices * 2},
      ],
      'bufferViews': [
        {'buffer': 0, 'byteOffset': 0, 'byteLength': numVertices * 12},
        {
          'buffer': 0,
          'byteOffset': numVertices * 12,
          'byteLength': numVertices * 12,
        },
        {
          'buffer': 0,
          'byteOffset': numVertices * 24,
          'byteLength': numIndices * 2,
        },
      ],
      'accessors': [
        {
          'bufferView': 0,
          'componentType': 5126,
          'count': numVertices,
          'type': 'VEC3',
          'min': [-radioExterno, 0.0, -radioExterno],
          'max': [radioExterno, 0.0, radioExterno],
        },
        {
          'bufferView': 1,
          'componentType': 5126,
          'count': numVertices,
          'type': 'VEC3',
        },
        {
          'bufferView': 2,
          'componentType': 5123,
          'count': numIndices,
          'type': 'SCALAR',
        },
      ],
    };

    final bin = BytesBuilder(copy: false)
      ..add(posiciones.buffer.asUint8List())
      ..add(normales.buffer.asUint8List())
      ..add(indices.buffer.asUint8List());
    return _ensamblarGlb(json, bin.toBytes());
  }

  /// Material PBR con color base y (opcionalmente) emisión de luz propia.
  static Map<String, dynamic> _material(List<double> color, double emisivo) => {
    'name': 'material',
    'doubleSided': true,
    'pbrMetallicRoughness': {
      'baseColorFactor': [color[0], color[1], color[2], 1.0],
      'metallicFactor': 0.05,
      'roughnessFactor': 0.95,
    },
    'emissiveFactor': [emisivo, emisivo, emisivo],
  };

  /// Ensambla el archivo GLB: cabecera + chunk JSON + chunk BIN.
  static Uint8List _ensamblarGlb(Map<String, dynamic> json, Uint8List bin) {
    // Chunk JSON (se rellena con espacios hasta múltiplo de 4).
    var jsonBytes = utf8.encode(jsonEncode(json));
    final int rellenoJson = (4 - jsonBytes.length % 4) % 4;
    if (rellenoJson > 0) {
      jsonBytes = Uint8List.fromList([
        ...jsonBytes,
        ...List<int>.filled(rellenoJson, 0x20),
      ]);
    }

    // Chunk BIN (se rellena con ceros hasta múltiplo de 4).
    var binBytes = bin;
    final int rellenoBin = (4 - binBytes.length % 4) % 4;
    if (rellenoBin > 0) {
      binBytes = Uint8List.fromList([
        ...binBytes,
        ...List<int>.filled(rellenoBin, 0x00),
      ]);
    }

    // Longitud total: cabecera (12) + 2 cabeceras de chunk (8 cada una) + datos.
    final int longitudTotal = 12 + 8 + jsonBytes.length + 8 + binBytes.length;
    final ByteData buffer = ByteData(longitudTotal);

    int offset = 0;

    // Cabecera GLB.
    buffer.setUint32(offset, 0x46546C67, Endian.little); // magia "glTF"
    buffer.setUint32(offset + 4, 2, Endian.little); // versión
    buffer.setUint32(offset + 8, longitudTotal, Endian.little);
    offset += 12;

    // Chunk JSON.
    buffer.setUint32(offset, jsonBytes.length, Endian.little);
    buffer.setUint32(offset + 4, 0x4E4F534A, Endian.little); // tipo "JSON"
    offset += 8;
    for (int i = 0; i < jsonBytes.length; i++) {
      buffer.setUint8(offset + i, jsonBytes[i]);
    }
    offset += jsonBytes.length;

    // Chunk BIN.
    buffer.setUint32(offset, binBytes.length, Endian.little);
    buffer.setUint32(offset + 4, 0x004E4942, Endian.little); // tipo "BIN\0"
    offset += 8;
    for (int i = 0; i < binBytes.length; i++) {
      buffer.setUint8(offset + i, binBytes[i]);
    }

    return buffer.buffer.asUint8List();
  }
}
