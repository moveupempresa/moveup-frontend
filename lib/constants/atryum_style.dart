import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'atryum_typography.dart';

/// Shared typography, colors and Material components for both appearances.
class AtryumStyle {
  static const silver = Color(0xffb1b1b1);
  static const ember = Color(0xffb32a15);
  static const blue = Color(0xff2962a2);
  static const graphite = Color(0xff343434);
  static const platinum = Color(0xfff1f1f1);
  static const black = Colors.black;
  static const white = Colors.white;
  static const inset = 18.0;
  static const gap = 8.0;
  static const capsule = BorderRadius.all(Radius.circular(64));
  static const poster = BorderRadius.all(Radius.circular(18));
  static const shadow = BoxShadow(
    color: Color(0x28000000),
    blurRadius: 12,
    offset: Offset(0, 3),
  );
  static const selection = LinearGradient(
    begin: Alignment(-.08, -1),
    end: Alignment(.08, 1),
    colors: [
      Color(0xff729edd),
      blue,
      Color(0xff142e58),
      Color(0xff193665),
      Color(0xff375e9f),
    ],
    stops: [0, .14, .53, .84, 1],
  );
  static const rim = Color(0xff88b5fa);
  static const posterLight = RadialGradient(
    center: Alignment(-.95, -.9),
    radius: 1.16,
    colors: [Color(0x992962a2), Color(0x142962a2), Color(0x28000000)],
  );
  static const shade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0x14000000),
      Color(0x09000000),
      Color(0xb0000000),
      Color(0xe0000000),
    ],
    stops: [0, .25, .65, 1],
  );

  final bool dark;
  const AtryumStyle._(this.dark);
  AtryumStyle(BuildContext context)
    : dark = Theme.of(context).brightness == Brightness.dark;

  Color get ink => dark ? white : black;
  Color get secondary => dark ? const Color(0xffd5d5d5) : graphite;
  Color get matte => dark ? const Color(0x96343434) : const Color(0x99ffffff);
  Color get glass => dark ? const Color(0xc2252525) : const Color(0xcdf1f1f1);
  Color get stroke => dark ? const Color(0x88f1f1f1) : const Color(0x81343434);
  Color get surface => dark ? const Color(0xff101010) : platinum;

  static ButtonStyle profileAction(BuildContext context) => TextButton.styleFrom(
    foregroundColor:Theme.of(context).colorScheme.onSurface,
    minimumSize:const Size(48,48),
    padding:const EdgeInsets.symmetric(horizontal:8),
  );

  static ThemeData theme(Brightness brightness) {
    TextStyle heading(double size, {bool heavy = false, Color? color}) =>
        AtryumTypography.heading(size, heavy: heavy).copyWith(color: color);
    final body = AtryumTypography.body;
    TextStyle control(double size, {Color? color}) =>
        AtryumTypography.control(size).copyWith(color: color);
    final style = AtryumStyle._(brightness == Brightness.dark);
    final scheme = ColorScheme.fromSeed(
      seedColor: blue,
      brightness: brightness,
      primary: style.dark ? rim : blue,
      onPrimary: style.dark ? black : white,
      secondary: style.dark ? silver : graphite,
      onSecondary: style.dark ? black : white,
      surface: style.surface,
      onSurface: style.ink,
      onSurfaceVariant: style.secondary,
      outline: style.secondary,
      outlineVariant: style.stroke.withValues(alpha: .28),
      surfaceContainerLowest: style.surface,
      surfaceContainerLow: style.panel,
      surfaceContainer: style.panel,
      surfaceContainerHigh: style.dark ? graphite : platinum,
      surfaceContainerHighest: style.dark
          ? const Color(0xff404040)
          : const Color(0xffdedede),
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      fontFamily: AtryumTypography.family,
    );
    final text = base.textTheme
        .copyWith(
          displayLarge: heading(54, heavy: true),
          displayMedium: heading(44, heavy: true),
          displaySmall: heading(36, heavy: true),
          headlineLarge: heading(32, heavy: true),
          headlineMedium: heading(27, heavy: true),
          headlineSmall: AtryumTypography.sectionTitle,
          titleLarge: heading(21, heavy: true),
          titleMedium: heading(17),
          titleSmall: heading(15),
          bodyLarge: body(16),
          bodyMedium: body(14),
          bodySmall: body(12),
          labelLarge: control(14),
          labelMedium: control(12),
          labelSmall: control(11),
        )
        .apply(bodyColor: style.ink, displayColor: style.ink);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: style.stroke),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: poster,
      side: BorderSide(color: style.stroke),
    );
    final pill = StadiumBorder(side: BorderSide(color: style.stroke));
    final activeText = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.disabled)) return null;
      return states.contains(WidgetState.selected) ? white : style.ink;
    });
    final activeFill = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.disabled)) return null;
      return states.contains(WidgetState.selected) ? blue : style.matte;
    });
    final action = FilledButton.styleFrom(
      minimumSize: const Size(64, 46),
      backgroundColor: blue,
      foregroundColor: white,
      textStyle: control(15),
      shape: const StadiumBorder(),
    );
    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: style.surface,
      canvasColor: style.panel,
      iconTheme: base.iconTheme.copyWith(color: style.ink),
      appBarTheme: AppBarTheme(
        systemOverlayStyle: style.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        foregroundColor: style.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: heading(23, heavy: true, color: style.ink),
        iconTheme: IconThemeData(color: style.ink, size: 23),
        actionsIconTheme: IconThemeData(color: style.ink, size: 23),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: style.ink,
        textColor: style.ink,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: style.secondary),
        minLeadingWidth: 24,
        horizontalTitleGap: 14,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: .28),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: style.matte,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: border.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: border.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
        labelStyle: body(15).copyWith(color: style.secondary),
        hintStyle: body(15).copyWith(color: style.secondary),
        prefixIconColor: style.ink,
        suffixIconColor: style.ink,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        backgroundColor: style.matte,
        selectedColor: blue,
        checkmarkColor: white,
        labelStyle: AtryumTypography.filter(13).copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => activeText.resolve(states) ?? style.secondary,
          ),
        ),
        side: BorderSide(color: style.stroke),
      ),
      cardTheme: base.cardTheme.copyWith(
        color: style.glass,
        elevation: 0,
        shape: shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(style: action),
      elevatedButtonTheme: ElevatedButtonThemeData(style: action),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 44),
          foregroundColor: style.ink,
          backgroundColor: style.matte,
          side: pill.side,
          textStyle: control(14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: control(14),
        ),
      ),
      toggleButtonsTheme: ToggleButtonsThemeData(
        borderRadius: capsule,
        color: style.ink,
        selectedColor: white,
        fillColor: blue,
        borderColor: style.stroke,
        selectedBorderColor: rim,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(control(13)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          ),
          foregroundColor: activeText,
          backgroundColor: activeFill,
          side: WidgetStatePropertyAll(pill.side),
        ),
      ),
      tabBarTheme: base.tabBarTheme.copyWith(
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: white,
        unselectedLabelColor: style.ink,
        labelStyle: control(14),
        unselectedLabelStyle: control(14),
        splashBorderRadius: capsule,
        indicator: const BoxDecoration(
          gradient: selection,
          borderRadius: capsule,
        ),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: style.panel,
        shape: shape,
        titleTextStyle: text.titleLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: style.panel,
        modalBackgroundColor: style.panel,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: style.panel,
        shape: shape,
        textStyle: text.bodyMedium,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: style.panel,
        shape: shape,
        headerForegroundColor: style.ink,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: style.panel,
        shape: shape,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: style.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: style.surface),
        shape: const RoundedRectangleBorder(borderRadius: poster),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: ember,
        textColor: white,
      ),
    );
  }

  Color get panel => dark ? const Color(0xff202020) : const Color(0xfffafafa);
}
