import 'package:flutter/material.dart';

import 'screens/pantalla_inicio.dart';

/// Punto de entrada de la aplicación "Sistema Solar AR".
void main() {
  runApp(const SistemaSolarApp());
}

/// Raíz de la aplicación: tema oscuro estilo espacial.
class SistemaSolarApp extends StatelessWidget {
  const SistemaSolarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sistema Solar AR',
      debugShowCheckedModeBanner: false,
      theme: _temaEspacial(),
      home: const PantallaInicio(),
    );
  }

  /// Tema oscuro con acentos violeta (estilo espacial).
  ThemeData _temaEspacial() {
    final ColorScheme esquema = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7C4DFF),
      brightness: Brightness.dark,
    ).copyWith(
      surface: const Color(0xFF10152B),
      onSurface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      scaffoldBackgroundColor: const Color(0xFF070A16),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: esquema.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              esquema.primary.withValues(alpha: 0.35),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xEE1A2040),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
