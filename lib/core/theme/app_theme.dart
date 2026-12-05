import 'package:flutter/material.dart';

/// Tema oscuro de Argos. La paleta (violeta, cian y rosa sobre casi negro) es la de
/// Descargas_Multimedia.
class AppTheme {
  static const Color background = Color(0xFF0B0B10);
  static const Color surface = Color(0xFF14141E);

  /// Texto secundario y iconos apagados.
  static const Color muted = Color(0xFF94A3B8);

  /// Violeta → azul de las acciones principales.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF8B5CF6), Color(0xFF2563EB)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: Color(0xFFA855F7),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF581C87),
      secondary: Color(0xFF38BDF8),
      onSecondary: background,
      secondaryContainer: Color(0xFF0369A1),
      tertiary: Color(0xFFF472B6),
      tertiaryContainer: Color(0xFF831843),
      error: Color(0xFFF87171),
      surface: surface,
      onSurface: Color(0xFFE2E8F0),
      surfaceContainerLowest: background,
      outline: Color(0xFF64748B),
      outlineVariant: Color(0xFF1E293B),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(backgroundColor: background, surfaceTintColor: Colors.transparent),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
      sliderTheme: const SliderThemeData(trackHeight: 3),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }
}
