import 'package:material_ui/material_ui.dart';

/// Centralized color palette. Never hardcode colors outside this file.
///
/// Every color that carries text has been checked against WCAG AA (4.5:1)
/// on the surface it sits on; the comments call out the ones that are for
/// decoration only.
class AppColors {
  AppColors._();

  /// Brand teal for buttons, links, icons and active states. 5.0:1 under
  /// white text and as text on white.
  static const primary = Color(0xFF0B7D72);
  static const primaryDark = Color(0xFF0B6F66);

  /// The darkest end of the brand curve.
  static const primaryDeep = Color(0xFF08524C);
  static const primaryLight = Color(0xFFDFF5F1);

  /// The brighter brand teal from the logo, for gradients, active underlines
  /// and decoration only. Too light to carry white text.
  static const primaryBright = Color(0xFF14A496);

  /// Accent teal for selected indicators, dots and progress (3:1, non-text).
  static const accent = Color(0xFF0E9083);

  static const secondary = Color(0xFFFF6B35);

  /// Orange that carries white text and orange links (5.2:1).
  static const secondaryDark = Color(0xFFC2410C);
  static const secondaryLight = Color(0xFFFFEADF);

  static const background = Color(0xFFF3F6F6);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFEEF2F3);

  static const textPrimary = Color(0xFF12222A);
  static const textSecondary = Color(0xFF4E5D66);

  /// Meta text: dates, counts, hints. 5.4:1 on white, so it stays readable.
  static const textMuted = Color(0xFF5C6B75);

  static const border = Color(0xFFE2E8EA);

  /// Outline of text fields and dropdowns; darker than [border] so empty
  /// fields stay visible on white cards.
  static const inputBorder = Color(0xFFC9D2D6);
  static const inputBorderDark = Color(0xFF3B4A50);
  static const divider = Color(0xFFECF0F1);

  static const success = Color(0xFF2FB170);
  static const error = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A623);
  static const info = Color(0xFF3B82F6);

  /// Deeper status shades for text and small solid badges on light
  /// surfaces, where the base colors are too pale to read (about 5:1).
  static const successDark = Color(0xFF1B7F4D);
  static const warningDark = Color(0xFFA9560B);
  static const errorDark = Color(0xFFC53030);
  static const infoDark = Color(0xFF1E4FA6);

  /// Tinted backgrounds behind the dark status shades (pills, tiles).
  static const successLight = Color(0xFFE3F5EB);
  static const warningLight = Color(0xFFFDF0DC);
  static const errorLight = Color(0xFFFDE6E6);
  static const infoLight = Color(0xFFE4EDFC);

  /// Extra accent for decorative tiles (quick actions, banners).
  static const violet = Color(0xFF6D4FD8);
  static const violetLight = Color(0xFFEDE8FC);

  /// Map markers, in the colors people know from Google Maps: the blue
  /// "you are here" dot and the red dropped pin.
  static const mapUserDot = Color(0xFF4285F4);
  static const mapPin = Color(0xFFEA4335);

  static const overlay = Color(0x66000000);

  /// Bottom-of-photo gradient end, so white text on images stays readable.
  static const scrim = Color(0xB3000000);

  // Dark theme
  static const backgroundDark = Color(0xFF0D1417);
  static const surfaceDark = Color(0xFF162024);
  static const surfaceAltDark = Color(0xFF1E292E);
  static const textPrimaryDark = Color(0xFFF2F5F6);
  static const textSecondaryDark = Color(0xFFA7B5BB);
  static const textMutedDark = Color(0xFF8D9DA4);
  static const borderDark = Color(0xFF2A363B);
  static const dividerDark = Color(0xFF263136);
  static const primaryLightDark = Color(0xFF15332F);
  static const secondaryLightDark = Color(0xFF3A2A20);

  /// Difficulty dots and labels; the dark shades so they read as text too.
  static const difficultyEasy = successDark;
  static const difficultyModerate = warningDark;
  static const difficultyHard = errorDark;

  static const List<Color> heroGradient = [primaryBright, primaryDark];

  /// The curved brand app bar and the home hero.
  static const List<Color> brandGradient = [primaryBright, primaryDark, primaryDeep];
  static const List<double> brandGradientStops = [0, 0.68, 1];

  /// The brand curve in the dark theme: deeper, so it does not glare.
  static const List<Color> brandGradientDark = [Color(0xFF0E7C72), Color(0xFF0A524B), Color(0xFF073B36)];

  /// Primary buttons and the center create button.
  static const List<Color> buttonGradient = [Color(0xFF0E8A7E), primaryDark];

  /// Behind a ride or place that has no photo: a calm teal dusk that the
  /// [MountainBackdrop] silhouettes sit on.
  static const List<Color> imagePlaceholderGradient = [
    Color(0xFF7FD3C9),
    Color(0xFF1C9C8F),
  ];

  /// Soft shadow under raised cards and floating bars.
  static const shadow = Color(0x1A16232B);

  /// Stronger, tinted shadow under the brand curve and tucked cards.
  static const shadowBrand = Color(0x660B6F66);
}
