import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
