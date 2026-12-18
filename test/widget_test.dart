import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:sistema_solar_ar/data/cuerpos_celestes.dart';
import 'package:sistema_solar_ar/models/cuerpo_celeste.dart';
import 'package:sistema_solar_ar/services/generador_glb.dart';

/// Pruebas unitarias de "Sistema Solar AR".
///
/// Se centran en la lógica pura (datos y generador de modelos 3D), que no
/// requiere un dispositivo con cámara ni ARCore.
void main() {
  group('Datos del sistema solar', () {
    test('contiene el Sol, los 8 planetas y las 7 lunas requeridas', () {
      final List<CuerpoCeleste> estrellas = cuerposCelestes
          .where((c) => c.tipo == TipoCuerpo.estrella)
          .toList();
      final List<CuerpoCeleste> planetasLista = cuerposCelestes
          .where((c) => c.tipo == TipoCuerpo.planeta)
          .toList();
      final List<CuerpoCeleste> lunasLista = cuerposCelestes
          .where((c) => c.tipo == TipoCuerpo.luna)
          .toList();

      expect(estrellas, hasLength(1));
      expect(estrellas.first.nombre, 'Sol');
      expect(planetasLista, hasLength(8));
      expect(lunasLista, hasLength(7));
    });

    test('incluye las lunas pedidas por el enunciado', () {
      final Set<String> nombres = lunas.map((c) => c.nombre).toSet();
      expect(
        nombres,
        containsAll({
          'Luna', // Tierra
          'Fobos',
          'Deimos', // Marte
          'Ío',
          'Europa',
          'Ganímedes',
          'Calisto', // Júpiter
        }),
      );
    });

    test(
      'todos los ids son únicos y las lunas orbitan un cuerpo existente',
      () {
        final Set<String> ids = cuerposCelestes.map((c) => c.id).toSet();
        expect(ids, hasLength(cuerposCelestes.length));

        for (final CuerpoCeleste luna in lunas) {
          expect(luna.orbitaA, isNotNull);
          expect(ids, contains(luna.orbitaA));
        }
      },
    );

    test('los tamaños relativos son coherentes (Júpiter > Saturno > …)', () {
      final CuerpoCeleste j = cuerposPorId['jupiter']!;
      final CuerpoCeleste s = cuerposPorId['saturno']!;
      final CuerpoCeleste t = cuerposPorId['tierra']!;
      final CuerpoCeleste m = cuerposPorId['mercurio']!;

      expect(j.radioEscena, greaterThan(s.radioEscena));
      expect(s.radioEscena, greaterThan(t.radioEscena));
      expect(t.radioEscena, greaterThan(m.radioEscena));
    });
  });

  group('Generador de modelos GLB', () {
    test('la esfera genera un GLB válido con malla y material', () {
      final Uint8List glb = GeneradorGlb.esfera(color: const [1, 0.5, 0.2]);

      // Cabecera: magia "glTF" + versión 2.
      expect(String.fromCharCodes(glb.sublist(0, 4)), 'glTF');
      expect(ByteData.sublistView(glb, 4, 8).getUint32(0, Endian.little), 2);
      expect(
        glb.length,
        ByteData.sublistView(glb, 8, 12).getUint32(0, Endian.little),
      );

      // Primer chunk: JSON válido de glTF 2.0.
      final int longitudJson = ByteData.sublistView(
        glb,
        12,
        16,
      ).getUint32(0, Endian.little);
      final String json = utf8.decode(glb.sublist(20, 20 + longitudJson));
      final Map<String, dynamic> documento =
          jsonDecode(json) as Map<String, dynamic>;

      expect(documento['asset']?['version'], '2.0');
      expect(documento['meshes'], isNotNull);
      expect(documento['materials'], isNotNull);
      expect(documento['buffers']?[0]?['byteLength'], isPositive);

      // Segundo chunk: BIN.
      expect(
        String.fromCharCodes(
          glb.sublist(20 + longitudJson + 4, 20 + longitudJson + 8),
        ),
        'BIN\u0000',
      );
    });

    test('el anillo genera un GLB válido', () {
      final Uint8List glb = GeneradorGlb.anillo(color: const [0.8, 0.8, 0.8]);
      expect(String.fromCharCodes(glb.sublist(0, 4)), 'glTF');
      expect(glb.length, greaterThan(1000));
    });

    test('la esfera tiene las caras hacia fuera (volumen positivo)', () {
      final Uint8List glb = GeneradorGlb.esfera(color: const [1, 0.5, 0.2]);
      final _MallaGlb malla = _leerMalla(glb);

      double volumen = 0;
      for (int t = 0; t < malla.indices.length; t += 3) {
        final _V3 a = malla.vertice(malla.indices[t]);
        final _V3 b = malla.vertice(malla.indices[t + 1]);
        final _V3 c = malla.vertice(malla.indices[t + 2]);
        volumen +=
            a.x * (b.y * c.z - b.z * c.y) -
            a.y * (b.x * c.z - b.z * c.x) +
            a.z * (b.x * c.y - b.y * c.x);
      }
      expect(volumen / 6, greaterThan(0));
    });

    test('el anillo mira hacia arriba (normal +Y)', () {
      final Uint8List glb = GeneradorGlb.anillo(color: const [0.8, 0.8, 0.8]);
      final _MallaGlb malla = _leerMalla(glb);

      final _V3 a = malla.vertice(malla.indices[0]);
      final _V3 b = malla.vertice(malla.indices[1]);
      final _V3 c = malla.vertice(malla.indices[2]);
      final double normalY =
          (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z);
      expect(normalY, greaterThan(0));
    });
  });
}

/// Malla mínima leída de un GLB generado por [GeneradorGlb].
class _MallaGlb {
  _MallaGlb(this._posiciones, this.indices);

  final Float32List _posiciones;
  final Uint16List indices;

  _V3 vertice(int indice) => _V3(
    _posiciones[indice * 3],
    _posiciones[indice * 3 + 1],
    _posiciones[indice * 3 + 2],
  );
}

class _V3 {
  const _V3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

/// Extrae posiciones e índices del primer chunk BIN del GLB.
_MallaGlb _leerMalla(Uint8List glb) {
  int u32(int offset) =>
      ByteData.sublistView(glb, offset, offset + 4).getUint32(0, Endian.little);

  final int longitudJson = u32(12);
  final int inicioBin = 20 + longitudJson + 8;
  final Map<String, dynamic> documento = jsonDecode(
    utf8.decode(glb.sublist(20, 20 + longitudJson)),
  ) as Map<String, dynamic>;

  final int numVertices = documento['accessors'][0]['count'] as int;
  final int numIndices = documento['accessors'][2]['count'] as int;
  final int offsetIndices = documento['bufferViews'][2]['byteOffset'] as int;

  final Float32List posiciones = Float32List.sublistView(
    glb,
    inicioBin,
    inicioBin + numVertices * 12,
  );
  final Uint16List indices = Uint16List.sublistView(
    glb,
    inicioBin + offsetIndices,
    inicioBin + offsetIndices + numIndices * 2,
  );
  return _MallaGlb(posiciones, indices);
}
