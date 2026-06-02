import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Cores principais ───────────────────────────────────────────
  static const primary      = Color(0xFFD4472A); // laranja Ngolarest
  static const primaryDark  = Color(0xFFAA3520);
  static const accent       = Color(0xFFF5A623);
  static const success      = Color(0xFF27AE60);
  static const danger       = Color(0xFFE74C3C);
  static const warning      = Color(0xFFF39C12);
  static const info         = Color(0xFF2980B9);

  // Estados de mesa
  static const mesaLivre     = Color(0xFF27AE60);
  static const mesaOcupada   = Color(0xFFE74C3C);
  static const mesaReservada = Color(0xFFF39C12);
  static const mesaInactiva  = Color(0xFF95A5A6);

  // ── Temas ──────────────────────────────────────────────────────
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
    ),
    textTheme: GoogleFonts.interTextTheme(),
    appBarTheme: AppBarTheme(
      backgroundColor: primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.all(0),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    scaffoldBackgroundColor: const Color(0xFFF5F5F5),
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
    ),
    textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
    scaffoldBackgroundColor: const Color(0xFF1A1A1A),
  );

  // ── Helper: cor do estado da mesa ─────────────────────────────
  static Color corEstadoMesa(String estado) => switch (estado) {
    'livre'     => mesaLivre,
    'ocupada'   => mesaOcupada,
    'reservada' => mesaReservada,
    _           => mesaInactiva,
  };
}
