import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../model.dart';
import 'color_combinations.dart';

void addFontLicenses() => LicenseRegistry.addLicense(() async* {
  for (final (family, file) in const [
    ('Nunito', 'OFL.txt'),
    ('Host Grotesk', 'HostGrotesk-OFL.txt'),
    ('Red Hat Display', 'RedHatDisplay-OFL.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      family,
    ], await rootBundle.loadString('assets/fonts/$file'));
  }
});

/// Flat colours shared by Mint grid, Grid, and Ring. Original has no palette,
/// so `MintPalette.of(context) == null` means the glass design is in use.
class MintPalette extends ThemeExtension<MintPalette> {
  const MintPalette._({
    required this.style,
    required this.background,
    required this.ink,
    required this.muted,
    required this.line,
    required this.soft,
    required this.fill,
    required this.onFill,
    required this.missed,
    required this.onMissed,
  });
  factory MintPalette(
    AppStyle style,
    Brightness brightness, {
    AppColor color = AppColor.mint,
    bool highContrast = false,
  }) {
    final dark = brightness == Brightness.dark;
    final set = combinations[color]!;
    final colors = dark ? set.dark : set.light;
    return MintPalette._(
      style: style,
      background: colors.background,
      ink: colors.ink,
      muted: highContrast ? colors.ink : colors.muted,
      line: highContrast ? colors.ink : colors.line,
      soft: colors.soft,
      fill: colors.fill,
      onFill: colors.onFill,
      missed: dark ? const Color(0xffff9a9f) : const Color(0xffa3142a),
      onMissed: dark ? const Color(0xff2b0508) : Colors.white,
    );
  }
  final AppStyle style;
  final Color background, ink, muted, line, soft, fill, onFill;
  final Color missed, onMissed;

  /// Mint grid uses rounded cards; Grid and Ring use flat rows and pills.
  bool get cards => style == AppStyle.mintGrid;
  static MintPalette? of(BuildContext context) =>
      Theme.of(context).extension<MintPalette>();
  @override
  MintPalette copyWith() => this;
  @override
  MintPalette lerp(MintPalette? other, double t) {
    if (other == null || identical(this, other)) return this;
    Color mix(Color Function(MintPalette) color) =>
        Color.lerp(color(this), color(other), t)!;
    return MintPalette._(
      style: t < .5 ? style : other.style,
      background: mix((p) => p.background),
      ink: mix((p) => p.ink),
      muted: mix((p) => p.muted),
      line: mix((p) => p.line),
      soft: mix((p) => p.soft),
      fill: mix((p) => p.fill),
      onFill: mix((p) => p.onFill),
      missed: mix((p) => p.missed),
      onMissed: mix((p) => p.onMissed),
    );
  }
}

abstract final class QadaTheme {
  static final _built = <Object, ThemeData>{};

  /// The same choices return the same theme. A new one after every saved
  /// prayer would restart the theme transition and rebuild the whole app
  /// while the prayer's own animation runs.
  static ThemeData build(
    Brightness brightness, {
    bool highContrast = false,
    AppStyle style = AppStyle.original,
    AppColor color = AppColor.mint,
  }) => _built[(brightness, highContrast, style, color)] ??= _build(
    brightness,
    highContrast,
    style,
    color,
  );

  static ThemeData _build(
    Brightness brightness,
    bool highContrast,
    AppStyle style,
    AppColor color,
  ) {
    final dark = brightness == Brightness.dark;
    final tint = Tint(color, brightness);
    final mint = style == AppStyle.original
        ? null
        : MintPalette(
            style,
            brightness,
            color: color,
            highContrast: highContrast,
          );
    final font = switch (style) {
      AppStyle.original => 'Nunito',
      AppStyle.mintGrid => 'Host Grotesk',
      AppStyle.grid || AppStyle.ring => 'Red Hat Display',
    };
    final primary =
        mint?.fill ??
        (dark
            ? tint.accent(const Color(0xffa4ebd0))
            : tint.accent(const Color(0xff166b51)));
    final foreground =
        mint?.ink ??
        (dark
            ? tint.accent(const Color(0xffedf9f2))
            : tint.accent(const Color(0xff173d31)));
    final muted =
        mint?.muted ??
        (dark
            ? tint.accent(const Color(0xffb5d8ca))
            : tint.accent(const Color(0xff4c7163)));
    final outline =
        mint?.ink ??
        (dark
            ? tint.accent(const Color(0xff6aaf95))
            : tint.accent(const Color(0xff639c86)));
    final surface =
        mint?.soft ??
        (dark
            ? tint.surface(const Color(0xff173a30))
            : tint.surface(const Color(0xfff4fcf7)));
    final scheme =
        ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
        ).copyWith(
          primary: primary,
          onPrimary:
              mint?.onFill ??
              (dark ? tint.accent(const Color(0xff082a20)) : Colors.white),
          primaryContainer:
              mint?.background ??
              (dark
                  ? tint.surface(const Color(0xff245844))
                  : tint.surface(const Color(0xffcaf2df))),
          onPrimaryContainer: foreground,
          surface: surface,
          onSurface: foreground,
          onSurfaceVariant: muted,
          outline: outline,
          error: mint?.missed,
          onError: mint?.onMissed,
          outlineVariant:
              mint?.line ?? outline.withValues(alpha: highContrast ? 1 : .42),
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(28),
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: font,
    );
    final controls = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      shape: WidgetStatePropertyAll(
        style == AppStyle.mintGrid
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
            : const StadiumBorder(),
      ),
      textStyle: WidgetStatePropertyAll(
        TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w800),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.disabled)
              ? outline.withValues(alpha: .24)
              : outline.withValues(alpha: highContrast ? 1 : .8),
          width: states.contains(WidgetState.focused) ? 2 : 1.2,
        ),
      ),
    );
    return base.copyWith(
      extensions: [?mint, tint],
      scaffoldBackgroundColor: Colors.transparent,
      textTheme: base.textTheme.copyWith(
        headlineSmall: TextStyle(
          fontFamily: font,
          fontSize: 27,
          fontWeight: FontWeight.w800,
          letterSpacing: -.65,
          color: foreground,
          height: 1.2,
        ),
        headlineMedium: TextStyle(
          fontFamily: font,
          fontSize: 34,
          fontWeight: FontWeight.w800,
          letterSpacing: -.8,
          color: foreground,
        ),
        titleLarge: TextStyle(
          fontFamily: font,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
        titleMedium: TextStyle(
          fontFamily: font,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
        bodyLarge: TextStyle(
          fontFamily: font,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
        bodyMedium: TextStyle(
          fontFamily: font,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: foreground,
          height: 1.4,
        ),
        bodySmall: TextStyle(
          fontFamily: font,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: muted,
          height: 1.35,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        toolbarHeight: 72,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      filledButtonTheme: FilledButtonThemeData(style: controls),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: controls.copyWith(
          backgroundColor: WidgetStatePropertyAll(
            surface.withValues(alpha: .4),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: controls.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: controls.copyWith(
          shape: const WidgetStatePropertyAll(CircleBorder()),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
          foregroundColor: WidgetStatePropertyAll(foreground),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        margin: const EdgeInsets.only(bottom: 10),
        shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: dark
            ? tint.accent(const Color(0xffa4ebd0))
            : tint.accent(const Color(0xff9ceac5)),
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: font,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w700,
            color: foreground,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 23,
            color: states.contains(WidgetState.selected)
                ? tint.accent(const Color(0xff103b2c))
                : foreground,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        side: BorderSide(color: outline, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStatePropertyAll(outline),
        trackOutlineWidth: const WidgetStatePropertyAll(1.2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface.withValues(alpha: highContrast ? 1 : .75),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(
            color: outline.withValues(alpha: .8),
            width: 1.2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide(color: primary, width: 2),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          shape: WidgetStatePropertyAll(shape),
          backgroundColor: WidgetStatePropertyAll(surface),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        color: surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: dark ? 0.4 : 0.2),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        dragHandleColor: outline,
        dragHandleSize: const Size(44, 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor:
            mint?.ink ??
            (dark
                ? tint.accent(const Color(0xffd1f5e5))
                : tint.accent(const Color(0xff163e31))),
        contentTextStyle: TextStyle(
          fontFamily: font,
          fontSize: 14,
          color:
              mint?.background ??
              (dark ? tint.accent(const Color(0xff13382b)) : Colors.white),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: primary.withValues(alpha: .16),
        circularTrackColor: primary.withValues(alpha: .15),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surface,
        shape: shape,
        dayStyle: TextStyle(
          fontFamily: font,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 24,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
        titleTextStyle: base.textTheme.titleMedium?.copyWith(
          fontFamily: font,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
        subtitleTextStyle: base.textTheme.bodySmall?.copyWith(
          fontFamily: font,
          fontSize: 13,
          color: muted,
        ),
      ),
    );
  }
}
