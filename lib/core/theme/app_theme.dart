import 'package:flutter/material.dart';

class AppTheme {
  static const Color seedColor = Color(0xFF5C5EF4);

  // Ref 1: electric indigo-violet hero energy
  static const Color heroPrimary = Color(0xFF5558EC);
  static const Color heroAccent = Color(0xFF7B7DFA);
  static const Color heroDeep = Color(0xFF3E40C9);

  // Ref 2: editorial crisp neutral light + obsidian dark
  static const Color _lightCanvas = Color(0xFFF3F4F8);
  static const Color _lightCard = Color(0xFFFFFFFF);
  static const Color _lightTrack = Color(0xFFE9EBF2);
  static const Color _lightBorder = Color(0xFFE2E4ED);
  static const Color _lightInputFill = Color(0xFFF7F8FC);
  static const Color _lightInk = Color(0xFF11131C);

  static const Color _darkCanvas = Color(0xFF0A0B0F);
  static const Color _darkCard = Color(0xFF13151E);
  static const Color _darkTrack = Color(0xFF1D202D);
  static const Color _darkBorder = Color(0xFF25293A);
  static const Color _darkInputFill = Color(0xFF0F111A);
  static const Color _darkInk = Color(0xFFF5F6FA);

  // Aksen status/kategori presisi
  static const Color accentOrange = Color(0xFFF97316);

  static Color inkColor(Brightness brightness) =>
      brightness == Brightness.dark ? _darkInk : _lightInk;

  static Color doneAccent(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xFF4ADE80)
          : const Color(0xFF16A34A);

  static Color pausedAccent(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xFFFBBF24)
          : const Color(0xFFF59E0B);

  static Color canvasSurface(Brightness brightness) =>
      brightness == Brightness.dark ? _darkCanvas : _lightCanvas;

  static Color cardSurface(Brightness brightness) =>
      brightness == Brightness.dark ? _darkCard : _lightCard;

  static Color trackSurface(Brightness brightness) =>
      brightness == Brightness.dark ? _darkTrack : _lightTrack;

  static Color cardBorder(Brightness brightness) =>
      brightness == Brightness.dark ? _darkBorder : _lightBorder;

  static LinearGradient heroGradient(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF1F2152),
          Color(0xFF393BC2),
          Color(0xFF5A5CE8),
        ],
        stops: [0.0, 0.55, 1.0],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF4B4DE6),
        Color(0xFF6668F7),
        Color(0xFF8A85FA),
      ],
      stops: [0.0, 0.55, 1.0],
    );
  }

  static ThemeData get lightTheme => _buildTheme(Brightness.light);

  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      primary: isDark ? const Color(0xFF8688FF) : heroPrimary,
      onPrimary: Colors.white,
    );
    final canvas = canvasSurface(brightness);
    final card = cardSurface(brightness);
    final border = cardBorder(brightness);
    final inputFill = isDark ? _darkInputFill : _lightInputFill;
    final ink = inkColor(brightness);
    final baseTextTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
    ).textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        iconTheme: IconThemeData(color: ink),
      ),
      cardTheme: CardThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          color: ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? Colors.white : _lightInk,
          foregroundColor: isDark ? _darkCanvas : Colors.white,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: heroPrimary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
        side: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.7),
          width: 1.5,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: heroPrimary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: CircleBorder(),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: card,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
