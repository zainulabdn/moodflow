
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';

/// Small black pill with white uppercase text, for the top-left of a tile.
class TagPill extends StatelessWidget {
  const TagPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text.toUpperCase(),
        style: jakarta(
          size: 9,
          weight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
