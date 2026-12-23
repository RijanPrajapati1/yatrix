import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';
import 'app_colors_ext.dart';
import 'app_dimensions.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final tokens = isDark ? AppColorsExt.dark : AppColorsExt.light;
    final background = tokens.background;
    final surface = tokens.surface;
    final textPrimary = tokens.textPrimary;
    final textSecondary = tokens.textSecondary;
    final border = tokens.border;
    final inputBorder = isDark ? AppColors.inputBorderDark : AppColors.inputBorder;

    // Seed a full Material scheme from our brand color so every slot
    // (tertiary, containers, outline, etc.) stays harmonious with the brand
    // instead of falling back to Flutter's baked-in defaults, then pin the
    // specific roles we brand explicitly.
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    ).copyWith(
      // On dark surfaces the deep brand teal is too dim to read as text or
      // an icon; the brighter logo teal carries links and accents there.
      primary: isDark ? AppColors.primaryBright : AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.secondary,
      onSecondary: Colors.white,
      error: AppColors.error,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      fontFamily: AppTextStyles.fontFamily,
      dividerColor: border,
      splashFactory: InkRipple.splashFactory,
      extensions: [tokens],
      // Plain AppBars are rare (the brand curve is the default); when one is
      // used it reads as part of the brand: teal, white text.
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.brandGradientDark[1] : AppColors.primaryDark,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: AppTextStyles.titleLg.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
      ),
      // Cards float on a soft shadow; the hairline border keeps their edge
      // visible in dark mode, where shadows disappear.
      cardTheme: CardThemeData(
        color: surface,
        elevation: AppDimensions.cardElevation,
        shadowColor: AppColors.shadow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          side: BorderSide(color: isDark ? border : border.withValues(alpha: 0.6)),
        ),
      ),
      textTheme: TextTheme(
        displayLarge: AppTextStyles.displayLg.copyWith(color: textPrimary),
        headlineMedium: AppTextStyles.headlineMd.copyWith(color: textPrimary),
        titleLarge: AppTextStyles.titleLg.copyWith(color: textPrimary),
        titleMedium: AppTextStyles.titleMd.copyWith(color: textPrimary),
        bodyLarge: AppTextStyles.bodyLg.copyWith(color: textPrimary),
        bodyMedium: AppTextStyles.bodyMd.copyWith(color: textSecondary),
        bodySmall: AppTextStyles.bodySm.copyWith(color: textSecondary),
        labelLarge: AppTextStyles.labelLg.copyWith(color: textPrimary),
        labelSmall: AppTextStyles.labelSm.copyWith(color: textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: tokens.surfaceAlt,
          disabledForegroundColor: tokens.textMuted,
          minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
          textStyle: AppTextStyles.button,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
          textStyle: AppTextStyles.button,
          side: BorderSide(color: isDark ? border : AppColors.inputBorder, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, AppDimensions.buttonHeight),
          textStyle: AppTextStyles.button,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? AppColors.primaryBright : AppColors.primary,
          textStyle: AppTextStyles.button,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? Colors.white : textSecondary,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? AppColors.primary : surface,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
        ),
      ),
      // Fields are white with a grey outline, so they read as tappable on
      // the grey page background and still sit cleanly on white cards.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.spaceMd,
          vertical: AppDimensions.spaceMd,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: BorderSide(color: inputBorder),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: BorderSide(color: border),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.2),
        ),
        hintStyle: AppTextStyles.bodyMd.copyWith(color: tokens.textMuted),
        // The base red is too pale for small text; the deep shade passes AA.
        errorStyle: AppTextStyles.bodySm.copyWith(
          color: isDark ? AppColors.error : AppColors.errorDark,
          fontWeight: FontWeight.w600,
        ),
        labelStyle: AppTextStyles.bodyMd.copyWith(color: textSecondary),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceAlt,
        labelStyle: AppTextStyles.labelSm.copyWith(color: textPrimary),
        // At least 40 px tall so chips are easy to hit.
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusPill),
        ),
        side: BorderSide.none,
      ),
      dividerTheme: DividerThemeData(color: tokens.divider, thickness: 1, space: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: border,
        dragHandleSize: const Size(40, 5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: AppTextStyles.bodyMd.copyWith(color: surface),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        titleTextStyle: AppTextStyles.titleLg.copyWith(color: textPrimary, fontWeight: FontWeight.w800),
        contentTextStyle: AppTextStyles.bodyLg.copyWith(color: textSecondary),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        highlightElevation: 6,
        extendedTextStyle: AppTextStyles.button,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: AppColors.shadow,
        textStyle: AppTextStyles.labelLg.copyWith(color: textPrimary, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          side: BorderSide(color: border),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        titleTextStyle: AppTextStyles.labelLg.copyWith(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
        subtitleTextStyle: AppTextStyles.bodySm.copyWith(color: textSecondary),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: isDark ? AppColors.primaryBright : AppColors.primaryDark,
        unselectedLabelColor: textSecondary,
        indicatorColor: AppColors.accent,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: border,
        labelStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: AppTextStyles.labelLg.copyWith(fontWeight: FontWeight.w600),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
    );
  }
}
