import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

/// Plus Jakarta Sans text style.
///
/// Always build styles through this helper instead of `copyWith(fontWeight:)`
/// on a theme style: google_fonts registers every weight as its own family,
/// so only this picks up the real Medium / SemiBold / Bold / ExtraBold files
/// bundled in `assets/google_fonts/`.
TextStyle jakarta({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? letterSpacing,
}) {
  return GoogleFonts.plusJakartaSans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

/// Named styles from the spec.
abstract final class AppText {
  /// Greeting, 28. Pass [bold] for the name part.
  static TextStyle greeting(BuildContext context, {bool bold = false}) =>
      jakarta(
        size: 28,
        weight: bold ? FontWeight.w800 : FontWeight.w400,
        color: context.palette.text,
        height: 1.15,
        letterSpacing: -0.4,
      );

  /// Screen titles.
  static TextStyle title(BuildContext context) => jakarta(
    size: 28,
    weight: FontWeight.w800,
    color: context.palette.text,
    height: 1.15,
    letterSpacing: -0.4,
  );

  /// Card titles.
  static TextStyle heading(BuildContext context, {Color? color}) => jakarta(
    size: 18,
    weight: FontWeight.w700,
    color: color ?? context.palette.text,
    height: 1.2,
  );

  /// Section labels: 11, uppercase, letter-spacing 1.2.
  static TextStyle label(BuildContext context, {Color? color}) => jakarta(
    size: 11,
    weight: FontWeight.w700,
    color: color ?? context.palette.muted,
    letterSpacing: 1.2,
  );

  /// Body, 14.
  static TextStyle body(BuildContext context, {Color? color}) => jakarta(
    size: 14,
    weight: FontWeight.w500,
    color: color ?? context.palette.text,
    height: 1.4,
  );

  /// Secondary body text.
  static TextStyle muted(BuildContext context, {double size = 14}) => jakarta(
    size: size,
    weight: FontWeight.w500,
    color: context.palette.muted,
    height: 1.4,
  );
}
