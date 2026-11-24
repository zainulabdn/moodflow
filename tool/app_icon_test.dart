// Draws the app icon from the character itself, so the icon always matches
// the app. Run with:
//
//   flutter test tool/app_icon_test.dart
//
// It writes the master artwork to build/app_icon/, and tool/install_app_icon.sh
// resizes those into the iOS and Android icon folders.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodflow/app/tokens.dart';
import 'package:moodflow/core/face/face_params.dart';
import 'package:moodflow/core/face/mood_face_painter.dart';
import 'package:moodflow/data/models/mood_type.dart';

const _size = 1024.0;

/// [faceScale] is the character's box as a share of the icon. [background]
/// null leaves the canvas transparent (the Android adaptive foreground).
Future<void> _render(String name, {required double faceScale, Color? background}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const full = Rect.fromLTWH(0, 0, _size, _size);

  if (background != null) {
    canvas.drawRect(full, Paint()..color = background);
    // A soft glow behind the character, like the splash.
    canvas.drawCircle(
      full.center,
      _size * 0.46,
      Paint()
        ..shader = ui.Gradient.radial(full.center, _size * 0.46, [
          AppColors.primary.withValues(alpha: 0.55),
          AppColors.primary.withValues(alpha: 0),
        ]),
    );
  }

  const mood = MoodType.great;
  final face = _size * faceScale;
  canvas.save();
  // The painter keeps the body a little below centre for the tuft; lift it
  // so the whole character sits in the middle of the icon.
  canvas.translate((_size - face) / 2, (_size - face) / 2 - face * 0.02);
  MoodFacePainter.fixed(
    FaceFrame(params: FaceParams.of(mood), bodyColor: mood.color),
    onDark: true,
  ).paint(canvas, Size.square(face));
  canvas.restore();

  final image = await recorder.endRecording().toImage(_size.toInt(), _size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('build/app_icon/$name.png');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('render the app icon', (tester) async {
    await tester.runAsync(() async {
      await _render('icon', faceScale: 0.74, background: AppColors.ink);
      // Android crops adaptive icons to the middle two thirds.
      await _render('foreground', faceScale: 0.5);
    });
  });
}
