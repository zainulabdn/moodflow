import 'dart:ui';

/// The seven moods. Order is the swipe order on the check-in screen.
enum MoodType {
  great('Great', Color(0xFFFFD166), 5.0),
  good('Good', Color(0xFF7BD389), 4.2),
  calm('Calm', Color(0xFF8EC5FC), 3.8),
  okay('Okay', Color(0xFFF0876B), 3.0),
  sad('Sad', Color(0xFF7C83DB), 1.8),
  anxious('Anxious', Color(0xFFB197FC), 2.0),
  angry('Angry', Color(0xFFEF6461), 1.2);

  const MoodType(this.label, this.color, this.score);

  final String label;

  /// Background colour of this mood.
  final Color color;

  /// How pleasant the mood is, from 1 (worst) to 5 (best). Used for trends
  /// and averages.
  final double score;

  /// A lighter version of [color], used for the character's body when it
  /// sits on a [color] background.
  Color get tint => Color.lerp(color, const Color(0xFFFFFFFF), 0.5)!;

  /// A very light wash of [color] for tile backgrounds.
  Color get wash => Color.lerp(color, const Color(0xFFFFFFFF), 0.72)!;

  MoodType get next => values[(index + 1) % values.length];
  MoodType get previous => values[(index - 1 + values.length) % values.length];

  static MoodType fromName(Object? name) {
    for (final mood in values) {
      if (mood.name == name) return mood;
    }
    return MoodType.okay;
  }

  /// The mood whose score is closest to [score]. Used to put a face on an
  /// average.
  static MoodType nearestTo(double score) {
    // Sad and anxious score almost the same, so averages only map onto the
    // five moods that form a clear scale.
    const scale = [great, good, calm, okay, sad, angry];
    var best = okay;
    var bestDistance = double.infinity;
    for (final mood in scale) {
      final distance = (mood.score - score).abs();
      if (distance < bestDistance) {
        best = mood;
        bestDistance = distance;
      }
    }
    return best;
  }
}
