import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryPurple = Color(0xFF6C3EF4);
  static const Color primaryLight = Color(0xFF9B6DFF);
  static const Color accentGold = Color(0xFFF4A83E);
  static const Color bgDark = Color(0xFF0A0A14);
  static const Color bgCard = Color(0xFF141428);
  static const Color glassWhite = Color(0x1AFFFFFF);
  static const Color borderWhite = Color(0x1AFFFFFF);
  static const Color meshAccent1 = Color(0xFF2D1B69);
  static const Color meshAccent2 = Color(0xFF1A1A40);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      primaryColor: primaryPurple,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryPurple,
        brightness: Brightness.dark,
        secondary: accentGold,
        surface: bgCard,
      ),
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
        headlineLarge: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        headlineMedium: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        titleLarge: GoogleFonts.outfit(fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bgDark,
        indicatorColor: primaryPurple.withValues(alpha: 0.2),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(color: primaryPurple, fontSize: 11, fontWeight: FontWeight.w600);
          }
          return const TextStyle(color: Colors.grey, fontSize: 11);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryPurple);
          }
          return const IconThemeData(color: Colors.grey);
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryPurple,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryPurple),
        ),
        labelStyle: const TextStyle(color: Colors.grey),
        prefixIconColor: primaryPurple,
      ),
    );
  }

  static BoxDecoration deepGlass({
    double blur = 24,
    double opacity = 0.06,
    double borderOpacity = 0.10,
    double radius = 20,
  }) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: opacity),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: borderOpacity)),
      boxShadow: [
        BoxShadow(
          color: primaryPurple.withValues(alpha: 0.08),
          blurRadius: blur,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.2),
          blurRadius: blur * 2,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  static BoxDecoration meshGradient({
    List<Color>? colors,
    double radius = 24,
  }) {
    return BoxDecoration(
      gradient: RadialGradient(
        colors: colors ?? [meshAccent1, bgDark, meshAccent2],
        stops: const [0.0, 0.5, 1.0],
        radius: 1.2,
        focal: const Alignment(-0.2, -0.3),
      ),
      borderRadius: BorderRadius.circular(radius),
    );
  }

  static BoxDecoration glassmorphism({
    double blur = 20,
    double opacity = 0.08,
    double borderOpacity = 0.12,
    double radius = 20,
  }) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: opacity),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: borderOpacity)),
      boxShadow: [
        BoxShadow(
          color: primaryPurple.withValues(alpha: 0.08),
          blurRadius: blur,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  static BoxDecoration gradientCard({
    List<Color>? colors,
    double radius = 20,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        colors: colors ?? [bgCard, meshAccent2],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    );
  }
}

class MeshGradientBackground extends StatelessWidget {
  final Widget child;

  const MeshGradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -100,
          right: -80,
          child: Container(
            width: 300,
            height: 300,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppTheme.primaryPurple.withValues(alpha: 0.12),
                  AppTheme.primaryPurple.withValues(alpha: 0.04),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.4, 1.0],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -60,
          left: -40,
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppTheme.accentGold.withValues(alpha: 0.08),
                  AppTheme.primaryPurple.withValues(alpha: 0.03),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.3, 1.0],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class GlassmorphicContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final double borderRadius;
  final double blurOpacity;

  const GlassmorphicContainer({
    super.key,
    required this.child,
    this.padding,
    this.width,
    this.height,
    this.borderRadius = 20,
    this.blurOpacity = 0.06,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: blurOpacity),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: child,
    );
  }
}
