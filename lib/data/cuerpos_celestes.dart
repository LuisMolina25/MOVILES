import 'package:flutter/material.dart';

import '../models/cuerpo_celeste.dart';

/// ============================================================================
/// DATOS DEL SISTEMA SOLAR
/// ============================================================================
/// Información astronómica real (NASA/JPL) en español, junto con los
/// parámetros de la escena AR en una escala ARTÍSTICA pensada para que todo
/// el sistema quepa en una habitación (~1,7 m de ancho).
///
/// Los radios de órbita y las velocidades NO están a escala real: solo
/// mantienen coherente el orden de los planetas, sus tamaños relativos y la
/// idea de que los interiores orbitan más rápido que los exteriores.
/// ============================================================================

/// Ángulo áureo: reparte visualmente los planetas por su órbita inicial.
const double _anguloAureo = 2.39996322972865332;

/// Nuestro Sol (centro de la escena).
const CuerpoCeleste sol = CuerpoCeleste(
  id: 'sol',
  nombre: 'Sol',
  tipo: TipoCuerpo.estrella,
  diametro: '1 392 700 km',
  distanciaAlSol: 'Es el centro del sistema solar',
  periodoOrbital: '≈ 230 millones de años (alrededor de la galaxia)',
  periodoRotacion: '≈ 27 días terrestres (en el ecuador)',
  temperatura: '5 505 °C en la fotosfera',
  lunas: '8 planetas y más de 290 lunas lo orbitan',
  datoCurioso:
      'Concentra el 99,86 % de la masa del sistema solar: en su interior cabrían 1,3 millones de Tierras.',
  color: Color(0xFFFFB300),
  esEmisivo: true,
  radioEscena: 0.09,
  radioOrbita: 0,
  velocidadOrbital: 0,
  velocidadRotacion: 0.070,
);

/// Mercurio — el planeta más pequeño y cercano al Sol.
const CuerpoCeleste mercurio = CuerpoCeleste(
  id: 'mercurio',
  nombre: 'Mercurio',
  tipo: TipoCuerpo.planeta,
  diametro: '4 879 km',
  distanciaAlSol: '57,9 millones de km (0,39 UA)',
  periodoOrbital: '88 días terrestres',
  periodoRotacion: '58,6 días terrestres',
  temperatura: '−173 °C a 427 °C',
  lunas: '0',
  datoCurioso:
      'Un día solar en Mercurio (de amanecer a amanecer) dura 176 días terrestres: el doble que su propio año.',
  color: Color(0xFF9C948C),
  esEmisivo: false,
  radioEscena: 0.010,
  radioOrbita: 0.14,
  velocidadOrbital: 0.214,
  velocidadRotacion: 0.105,
  faseInicial: _anguloAureo * 1,
);

/// Venus — el planeta más caliente del sistema solar.
const CuerpoCeleste venus = CuerpoCeleste(
  id: 'venus',
  nombre: 'Venus',
  tipo: TipoCuerpo.planeta,
  diametro: '12 104 km',
  distanciaAlSol: '108,2 millones de km (0,72 UA)',
  periodoOrbital: '225 días terrestres',
  periodoRotacion: '243 días terrestres (retrógrada)',
  temperatura: '464 °C de media (el planeta más caliente)',
  lunas: '0',
  datoCurioso:
      'Gira «al revés»: allí el Sol sale por el oeste. Además, su día dura más que su año.',
  color: Color(0xFFE3C16F),
  esEmisivo: false,
  radioEscena: 0.016,
  radioOrbita: 0.19,
  velocidadOrbital: 0.158,
  velocidadRotacion: 0.052,
  faseInicial: _anguloAureo * 2,
);

/// La Tierra — nuestro hogar.
const CuerpoCeleste tierra = CuerpoCeleste(
  id: 'tierra',
  nombre: 'Tierra',
  tipo: TipoCuerpo.planeta,
  diametro: '12 742 km',
  distanciaAlSol: '149,6 millones de km (1 UA)',
  periodoOrbital: '365,25 días',
  periodoRotacion: '23 h 56 min',
  temperatura: '15 °C de media',
  lunas: '1',
  datoCurioso:
      'Es el único lugar conocido del universo que alberga vida, y el 71 % de su superficie está cubierta de agua.',
  color: Color(0xFF3D7BD9),
  esEmisivo: false,
  radioEscena: 0.017,
  radioOrbita: 0.24,
  velocidadOrbital: 0.125,
  velocidadRotacion: 0.157,
  faseInicial: _anguloAureo * 3,
);

/// La Luna — satélite natural de la Tierra.
const CuerpoCeleste luna = CuerpoCeleste(
  id: 'luna',
  nombre: 'Luna',
  tipo: TipoCuerpo.luna,
  diametro: '3 474 km',
  distanciaAlSol: '384 400 km de la Tierra',
  periodoOrbital: '27,3 días (alrededor de la Tierra)',
  periodoRotacion: '27,3 días (acoplamiento de marea)',
  temperatura: '−173 °C a 127 °C',
  lunas: '—',
  datoCurioso:
      'Se aleja de la Tierra unos 3,8 cm al año y siempre nos muestra la misma cara.',
  color: Color(0xFFC9C9C9),
  esEmisivo: false,
  radioEscena: 0.008,
  radioOrbita: 0.032,
  velocidadOrbital: 0.180,
  velocidadRotacion: 0.126,
  orbitaA: 'tierra',
  faseInicial: _anguloAureo * 4,
);

/// Marte — el planeta rojo.
const CuerpoCeleste marte = CuerpoCeleste(
  id: 'marte',
  nombre: 'Marte',
  tipo: TipoCuerpo.planeta,
  diametro: '6 779 km',
  distanciaAlSol: '227,9 millones de km (1,52 UA)',
  periodoOrbital: '687 días terrestres',
  periodoRotacion: '24 h 37 min',
  temperatura: '−63 °C de media',
  lunas: '2',
  datoCurioso:
      'Alberga el volcán más grande del sistema solar: el Monte Olimpo, de 21,9 km de altura.',
  color: Color(0xFFC1440E),
  esEmisivo: false,
  radioEscena: 0.013,
  radioOrbita: 0.30,
  velocidadOrbital: 0.100,
  velocidadRotacion: 0.180,
  faseInicial: _anguloAureo * 5,
);

/// Fobos — la mayor luna de Marte.
const CuerpoCeleste fobos = CuerpoCeleste(
  id: 'fobos',
  nombre: 'Fobos',
  tipo: TipoCuerpo.luna,
  diametro: '22,5 km',
  distanciaAlSol: 'Orbita Marte (a 227,9 millones de km del Sol)',
  periodoOrbital: '0,32 días (7 h 39 min) alrededor de Marte',
  periodoRotacion: 'Síncrona (siempre muestra la misma cara a Marte)',
  temperatura: '≈ −40 °C',
  lunas: '—',
  datoCurioso:
      'Orbita tan cerca de Marte que dentro de ~50 millones de años se estrellará contra él o se romperá formando un anillo.',
  color: Color(0xFF8A8378),
  esEmisivo: false,
  radioEscena: 0.0035,
  radioOrbita: 0.024,
  velocidadOrbital: 0.524,
  velocidadRotacion: 0.25,
  orbitaA: 'marte',
  faseInicial: _anguloAureo * 6,
);

/// Deimos — la menor luna de Marte.
const CuerpoCeleste deimos = CuerpoCeleste(
  id: 'deimos',
  nombre: 'Deimos',
  tipo: TipoCuerpo.luna,
  diametro: '12,4 km',
  distanciaAlSol: 'Orbita Marte (a 227,9 millones de km del Sol)',
  periodoOrbital: '1,26 días (30 h) alrededor de Marte',
  periodoRotacion: 'Síncrona',
  temperatura: '≈ −40 °C',
  lunas: '—',
  datoCurioso:
      'Es una de las lunas más pequeñas del sistema solar: cabría entera en una ciudad mediana.',
  color: Color(0xFF9B9389),
  esEmisivo: false,
  radioEscena: 0.0030,
  radioOrbita: 0.030,
  velocidadOrbital: 0.314,
  velocidadRotacion: 0.20,
  orbitaA: 'marte',
  faseInicial: _anguloAureo * 7,
);

/// Júpiter — el gigante gaseoso.
const CuerpoCeleste jupiter = CuerpoCeleste(
  id: 'jupiter',
  nombre: 'Júpiter',
  tipo: TipoCuerpo.planeta,
  diametro: '139 820 km',
  distanciaAlSol: '778,5 millones de km (5,2 UA)',
  periodoOrbital: '11,86 años terrestres',
  periodoRotacion: '9 h 56 min (la más rápida del sistema solar)',
  temperatura: '−108 °C en la capa de nubes',
  lunas: '95',
  datoCurioso:
      'Su Gran Mancha Roja es una tormenta más grande que la Tierra que lleva activa cientos de años.',
  color: Color(0xFFD8A05E),
  esEmisivo: false,
  radioEscena: 0.050,
  radioOrbita: 0.42,
  velocidadOrbital: 0.071,
  velocidadRotacion: 0.251,
  faseInicial: _anguloAureo * 8,
);

/// Ío — la luna volcánica de Júpiter.
const CuerpoCeleste io = CuerpoCeleste(
  id: 'io',
  nombre: 'Ío',
  tipo: TipoCuerpo.luna,
  diametro: '3 643 km',
  distanciaAlSol: 'Orbita Júpiter (a 778,5 millones de km del Sol)',
  periodoOrbital: '1,77 días alrededor de Júpiter',
  periodoRotacion: 'Síncrona',
  temperatura: '−143 °C de media (volcanes a más de 1 600 °C)',
  lunas: '—',
  datoCurioso:
      'Es el cuerpo con mayor actividad volcánica del sistema solar: tiene cientos de volcanes activos.',
  color: Color(0xFFE8C547),
  esEmisivo: false,
  radioEscena: 0.0065,
  radioOrbita: 0.078,
  velocidadOrbital: 0.251,
  velocidadRotacion: 0.30,
  orbitaA: 'jupiter',
  faseInicial: _anguloAureo * 9,
);

/// Europa — la luna helada de Júpiter.
const CuerpoCeleste europa = CuerpoCeleste(
  id: 'europa',
  nombre: 'Europa',
  tipo: TipoCuerpo.luna,
  diametro: '3 122 km',
  distanciaAlSol: 'Orbita Júpiter (a 778,5 millones de km del Sol)',
  periodoOrbital: '3,55 días alrededor de Júpiter',
  periodoRotacion: 'Síncrona',
  temperatura: '≈ −160 °C en superficie',
  lunas: '—',
  datoCurioso:
      'Bajo su corteza de hielo esconde un océano con el doble de agua que todos los océanos de la Tierra.',
  color: Color(0xFFD9CDB8),
  esEmisivo: false,
  radioEscena: 0.0060,
  radioOrbita: 0.088,
  velocidadOrbital: 0.196,
  velocidadRotacion: 0.25,
  orbitaA: 'jupiter',
  faseInicial: _anguloAureo * 10,
);

/// Ganímedes — la luna más grande del sistema solar.
const CuerpoCeleste ganimedes = CuerpoCeleste(
  id: 'ganimedes',
  nombre: 'Ganímedes',
  tipo: TipoCuerpo.luna,
  diametro: '5 268 km',
  distanciaAlSol: 'Orbita Júpiter (a 778,5 millones de km del Sol)',
  periodoOrbital: '7,15 días alrededor de Júpiter',
  periodoRotacion: 'Síncrona',
  temperatura: '≈ −160 °C',
  lunas: '—',
  datoCurioso:
      'Es la luna más grande del sistema solar: supera en tamaño al planeta Mercurio.',
  color: Color(0xFFA99A8C),
  esEmisivo: false,
  radioEscena: 0.0090,
  radioOrbita: 0.098,
  velocidadOrbital: 0.157,
  velocidadRotacion: 0.25,
  orbitaA: 'jupiter',
  faseInicial: _anguloAureo * 11,
);

/// Calisto — la luna más craterizada de Júpiter.
const CuerpoCeleste calisto = CuerpoCeleste(
  id: 'calisto',
  nombre: 'Calisto',
  tipo: TipoCuerpo.luna,
  diametro: '4 821 km',
  distanciaAlSol: 'Orbita Júpiter (a 778,5 millones de km del Sol)',
  periodoOrbital: '16,7 días alrededor de Júpiter',
  periodoRotacion: 'Síncrona',
  temperatura: '≈ −139 °C',
  lunas: '—',
  datoCurioso:
      'Tiene la superficie con más cráteres de todo el sistema solar: un registro de 4 000 millones de años de impactos.',
  color: Color(0xFF6E6259),
  esEmisivo: false,
  radioEscena: 0.0080,
  radioOrbita: 0.108,
  velocidadOrbital: 0.126,
  velocidadRotacion: 0.22,
  orbitaA: 'jupiter',
  faseInicial: _anguloAureo * 12,
);

/// Saturno — el señor de los anillos.
const CuerpoCeleste saturno = CuerpoCeleste(
  id: 'saturno',
  nombre: 'Saturno',
  tipo: TipoCuerpo.planeta,
  diametro: '116 460 km',
  distanciaAlSol: '1 434 millones de km (9,5 UA)',
  periodoOrbital: '29,4 años terrestres',
  periodoRotacion: '10 h 42 min',
  temperatura: '−139 °C de media',
  lunas: '146',
  datoCurioso:
      'Sus anillos miden unos 280 000 km de ancho, pero su espesor medio es de apenas 10 metros.',
  color: Color(0xFFE3D19A),
  esEmisivo: false,
  radioEscena: 0.042,
  radioOrbita: 0.56,
  velocidadOrbital: 0.054,
  velocidadRotacion: 0.224,
  tieneAnillos: true,
  faseInicial: _anguloAureo * 13,
);

/// Urano — el gigante helado que gira «acostado».
const CuerpoCeleste urano = CuerpoCeleste(
  id: 'urano',
  nombre: 'Urano',
  tipo: TipoCuerpo.planeta,
  diametro: '50 724 km',
  distanciaAlSol: '2 871 millones de km (19,2 UA)',
  periodoOrbital: '84 años terrestres',
  periodoRotacion: '17 h 14 min (retrógrada)',
  temperatura: '−195 °C de media',
  lunas: '28',
  datoCurioso:
      'Gira «acostado»: su eje está inclinado 98°, así que sus polos apuntan casi directamente al Sol.',
  color: Color(0xFF93D6D8),
  esEmisivo: false,
  radioEscena: 0.028,
  radioOrbita: 0.68,
  velocidadOrbital: 0.044,
  velocidadRotacion: 0.140,
  inclinacionEje: 1.71, // ≈ 98° en radianes
  faseInicial: _anguloAureo * 14,
);

/// Neptuno — el planeta más lejano y ventoso.
const CuerpoCeleste neptuno = CuerpoCeleste(
  id: 'neptuno',
  nombre: 'Neptuno',
  tipo: TipoCuerpo.planeta,
  diametro: '49 244 km',
  distanciaAlSol: '4 495 millones de km (30,1 UA)',
  periodoOrbital: '165 años terrestres',
  periodoRotacion: '16 h 6 min',
  temperatura: '−201 °C de media',
  lunas: '16',
  datoCurioso:
      'Tiene los vientos más rápidos del sistema solar: superan los 2 100 km/h.',
  color: Color(0xFF4368C4),
  esEmisivo: false,
  radioEscena: 0.027,
  radioOrbita: 0.80,
  velocidadOrbital: 0.038,
  velocidadRotacion: 0.157,
  faseInicial: _anguloAureo * 15,
);

/// Lista completa de cuerpos celestes de la experiencia.
const List<CuerpoCeleste> cuerposCelestes = [
  sol,
  mercurio,
  venus,
  tierra,
  luna,
  marte,
  fobos,
  deimos,
  jupiter,
  io,
  europa,
  ganimedes,
  calisto,
  saturno,
  urano,
  neptuno,
];

/// Solo los planetas (8), en orden de cercanía al Sol.
List<CuerpoCeleste> get planetas =>
    cuerposCelestes.where((c) => c.tipo == TipoCuerpo.planeta).toList();

/// Solo las lunas.
List<CuerpoCeleste> get lunas =>
    cuerposCelestes.where((c) => c.tipo == TipoCuerpo.luna).toList();

/// Mapa id → cuerpo para búsquedas rápidas.
final Map<String, CuerpoCeleste> cuerposPorId = {
  for (final c in cuerposCelestes) c.id: c,
};

/// Lunas que orbitan al cuerpo con el [id] indicado.
List<CuerpoCeleste> lunasDe(String id) =>
    cuerposCelestes.where((c) => c.orbitaA == id).toList();
