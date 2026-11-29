import 'package:flutter/material.dart';

/// Design tokens from SPEC.md section 3.
abstract final class AppColors {
  static const bg = Color(0xFFFFFFFF);
  static const surface = Color(0xFFF4F4FA);
  static const ink = Color(0xFF14142B);
  static const primary = Color(0xFF6C5CE7);
  static const coral = Color(0xFFF0876B);
  static const sun = Color(0xFFF5D547);
  static const badge = Color(0xFFFF8A3D);
  static const muted = Color(0xFF9A9AB0);
}

abstract final class AppRadius {
  static const card = 24.0;
  static const tile = 20.0;
  static const pill = 999.0;
  static const sheet = 32.0;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
}

/// Bottom space every tab screen leaves free so content clears the
/// floating nav bar.
const double kNavClearance = 124;
