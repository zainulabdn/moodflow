import 'dart:ui';

/// How the check-in screen was opened. Decides its entrance transition and
/// carries a reflection that is waiting for a mood.
class CheckinLaunch {
  const CheckinLaunch({
    this.originRect,
    this.revealCenter,
    this.draftNote,
    this.draftTags = const [],
    this.promptId,
  });

  /// Opened from the Home hero card: the card's rectangle on screen. The
  /// page grows out of it (container transform).
  final Rect? originRect;

  /// Opened from the "+" button: its centre on screen. The page opens with a
  /// circular reveal from there.
  final Offset? revealCenter;

  /// A reflection written before any check-in existed today. It is saved
  /// together with the check-in.
  final String? draftNote;
  final List<String> draftTags;
  final String? promptId;
}
