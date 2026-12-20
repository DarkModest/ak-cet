import 'package:material_ui/material_ui.dart';

@immutable
final class AkCetTokens extends ThemeExtension<AkCetTokens> {
  const AkCetTokens({
    required this.bgPage,
    required this.bgSurface,
    required this.bgSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentTint,
    required this.borderHairline,
    required this.statusPass,
    required this.statusPassBg,
    required this.statusFlag,
    required this.statusFlagBg,
    required this.statusError,
    required this.statusErrorBg,
  });

  static const AkCetTokens light = AkCetTokens(
    bgPage: Color(0xFFF4F6F9),
    bgSurface: Color(0xFFFFFFFF),
    bgSubtle: Color(0xFFEAEFF5),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF526071),
    accent: Color(0xFF1E40AF),
    accentHover: Color(0xFF1E3A8A),
    accentTint: Color(0xFFDBEAFE),
    borderHairline: Color(0xFFD5DCE6),
    statusPass: Color(0xFF116B45),
    statusPassBg: Color(0xFFE6F4ED),
    statusFlag: Color(0xFF9A4D00),
    statusFlagBg: Color(0xFFFEF3C7),
    statusError: Color(0xFFB91C1C),
    statusErrorBg: Color(0xFFFEE2E2),
  );

  static const AkCetTokens dark = AkCetTokens(
    bgPage: Color(0xFF0F172A),
    bgSurface: Color(0xFF162032),
    bgSubtle: Color(0xFF1E293B),
    textPrimary: Color(0xFFE2E8F0),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF94A3B8),
    accent: Color(0xFF60A5FA),
    accentHover: Color(0xFF3B82F6),
    accentTint: Color(0xFF1E3A5F),
    borderHairline: Color(0xFF263449),
    statusPass: Color(0xFF34D399),
    statusPassBg: Color(0xFF064E3B),
    statusFlag: Color(0xFFFBBF24),
    statusFlagBg: Color(0xFF451A03),
    statusError: Color(0xFFF87171),
    statusErrorBg: Color(0xFF450A0A),
  );

  final Color bgPage;
  final Color bgSurface;
  final Color bgSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentHover;
  final Color accentTint;
  final Color borderHairline;
  final Color statusPass;
  final Color statusPassBg;
  final Color statusFlag;
  final Color statusFlagBg;
  final Color statusError;
  final Color statusErrorBg;

  static AkCetTokens of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<AkCetTokens>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AkCetTokens copyWith({
    Color? bgPage,
    Color? bgSurface,
    Color? bgSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentTint,
    Color? borderHairline,
    Color? statusPass,
    Color? statusPassBg,
    Color? statusFlag,
    Color? statusFlagBg,
    Color? statusError,
    Color? statusErrorBg,
  }) {
    return AkCetTokens(
      bgPage: bgPage ?? this.bgPage,
      bgSurface: bgSurface ?? this.bgSurface,
      bgSubtle: bgSubtle ?? this.bgSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      accentHover: accentHover ?? this.accentHover,
      accentTint: accentTint ?? this.accentTint,
      borderHairline: borderHairline ?? this.borderHairline,
      statusPass: statusPass ?? this.statusPass,
      statusPassBg: statusPassBg ?? this.statusPassBg,
      statusFlag: statusFlag ?? this.statusFlag,
      statusFlagBg: statusFlagBg ?? this.statusFlagBg,
      statusError: statusError ?? this.statusError,
      statusErrorBg: statusErrorBg ?? this.statusErrorBg,
    );
  }

  @override
  AkCetTokens lerp(ThemeExtension<AkCetTokens>? other, double t) {
    if (other is! AkCetTokens) {
      return this;
    }
    return AkCetTokens(
      bgPage: Color.lerp(bgPage, other.bgPage, t) ?? bgPage,
      bgSurface: Color.lerp(bgSurface, other.bgSurface, t) ?? bgSurface,
      bgSubtle: Color.lerp(bgSubtle, other.bgSubtle, t) ?? bgSubtle,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentHover: Color.lerp(accentHover, other.accentHover, t) ?? accentHover,
      accentTint: Color.lerp(accentTint, other.accentTint, t) ?? accentTint,
      borderHairline:
          Color.lerp(borderHairline, other.borderHairline, t) ?? borderHairline,
      statusPass: Color.lerp(statusPass, other.statusPass, t) ?? statusPass,
      statusPassBg:
          Color.lerp(statusPassBg, other.statusPassBg, t) ?? statusPassBg,
      statusFlag: Color.lerp(statusFlag, other.statusFlag, t) ?? statusFlag,
      statusFlagBg:
          Color.lerp(statusFlagBg, other.statusFlagBg, t) ?? statusFlagBg,
      statusError: Color.lerp(statusError, other.statusError, t) ?? statusError,
      statusErrorBg:
          Color.lerp(statusErrorBg, other.statusErrorBg, t) ?? statusErrorBg,
    );
  }
}

abstract final class AkCetMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration emphasis = Duration(milliseconds: 420);
  static const Curve curve = Curves.easeOutCubic;

  static Duration of(BuildContext context, Duration base) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
  }

  static Widget fadeSlideTransition(
    Widget child,
    Animation<double> animation, {
    Offset beginOffset = const Offset(0, 0.025),
  }) {
    final CurvedAnimation curved = CurvedAnimation(
      parent: animation,
      curve: curve,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: beginOffset,
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

abstract final class AkCetTheme {
  static const String uiFontFamily = 'PlusJakartaSans';
  static const String passageFontFamily = uiFontFamily;
  static const List<String> cjkFontFallback = <String>[
    'Microsoft YaHei',
    'PingFang SC',
    'Noto Sans SC',
    'sans-serif',
  ];

  static ThemeData light() => _buildTheme(
        brightness: Brightness.light,
        tokens: AkCetTokens.light,
      );

  static ThemeData dark() => _buildTheme(
        brightness: Brightness.dark,
        tokens: AkCetTokens.dark,
      );

  static TextStyle passageStyle(AkCetTokens tokens, {double scale = 1.0}) {
    return TextStyle(
      fontFamily: passageFontFamily,
      fontFamilyFallback: cjkFontFallback,
      fontSize: 18 * scale,
      height: 1.72,
      color: tokens.textPrimary,
    );
  }

  static TextStyle tabularStyle(TextStyle base) {
    return base.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AkCetTokens tokens,
  }) {
    final BorderSide hairlineSide = BorderSide(
      color: tokens.borderHairline,
      width: 1,
    );
    final Color onAccent = brightness == Brightness.light
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF0F172A);

    final ColorScheme colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.accent,
      onPrimary: onAccent,
      primaryContainer: tokens.accentTint,
      onPrimaryContainer: tokens.textPrimary,
      secondary: tokens.textSecondary,
      onSecondary: onAccent,
      secondaryContainer: tokens.bgSubtle,
      onSecondaryContainer: tokens.textPrimary,
      tertiary: tokens.statusFlag,
      onTertiary: onAccent,
      tertiaryContainer: tokens.statusFlagBg,
      onTertiaryContainer: tokens.statusFlag,
      error: tokens.statusError,
      onError: onAccent,
      errorContainer: tokens.statusErrorBg,
      onErrorContainer: tokens.statusError,
      surface: tokens.bgSurface,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.borderHairline,
      outlineVariant: tokens.borderHairline,
      shadow: Colors.transparent,
      scrim: const Color(0x660F172A),
      inverseSurface: tokens.textPrimary,
      onInverseSurface: tokens.bgSurface,
      inversePrimary: tokens.accentHover,
      surfaceContainerLowest: tokens.bgSurface,
      surfaceContainerLow: tokens.bgPage,
      surfaceContainer: tokens.bgSubtle,
      surfaceContainerHigh: tokens.bgSubtle,
      surfaceContainerHighest: tokens.bgSubtle,
    );

    final OutlineInputBorder inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: hairlineSide,
    );

    final ButtonStyle flatButtonStyle = ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      alignment: Alignment.center,
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 38)),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
    final ButtonStyle flatTextButtonStyle = flatButtonStyle.copyWith(
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 36)),
    );

    final ThemeData baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: uiFontFamily,
      fontFamilyFallback: cjkFontFallback,
      colorScheme: colorScheme,
    );
    final TextTheme unifiedTextTheme = baseTheme.textTheme.apply(
      fontFamily: uiFontFamily,
      fontFamilyFallback: cjkFontFallback,
    );
    final TextStyle unifiedHintStyle = TextStyle(
      fontFamily: uiFontFamily,
      fontFamilyFallback: cjkFontFallback,
      color: tokens.textMuted,
    );
    final TextStyle unifiedLabelStyle = TextStyle(
      fontFamily: uiFontFamily,
      fontFamilyFallback: cjkFontFallback,
      color: tokens.textSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: uiFontFamily,
      fontFamilyFallback: cjkFontFallback,
      textTheme: unifiedTextTheme,
      primaryTextTheme: baseTheme.primaryTextTheme.apply(
        fontFamily: uiFontFamily,
        fontFamilyFallback: cjkFontFallback,
      ),
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.bgPage,
      canvasColor: tokens.bgPage,
      cardColor: tokens.bgSurface,
      dividerColor: tokens.borderHairline,
      shadowColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: tokens.bgSurface,
        foregroundColor: tokens.textPrimary,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: Border(bottom: hairlineSide),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: hairlineSide,
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: hairlineSide,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: 0,
        color: tokens.bgSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: hairlineSide,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.borderHairline,
        thickness: 1,
        space: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: flatButtonStyle),
      filledButtonTheme: FilledButtonThemeData(style: flatButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: flatButtonStyle.copyWith(
          side: WidgetStatePropertyAll<BorderSide>(hairlineSide),
          foregroundColor: WidgetStatePropertyAll<Color>(tokens.textPrimary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: flatTextButtonStyle),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.bgSurface,
        hintStyle: unifiedHintStyle,
        labelStyle: unifiedLabelStyle,
        floatingLabelStyle: unifiedLabelStyle,
        helperStyle: unifiedLabelStyle,
        errorStyle: TextStyle(
          fontFamily: uiFontFamily,
          fontFamilyFallback: cjkFontFallback,
          color: tokens.statusError,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: tokens.statusError, width: 1),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
    );
  }
}
