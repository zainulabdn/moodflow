# MoodFlow

An animated mood journal built with Flutter: daily check-ins, guided
reflections and insights into your patterns. Everything is stored on the
device. The full brief is in [SPEC.md](SPEC.md).

## Run

```sh
flutter pub get
flutter run            # pick a simulator or device when asked
```

Requirements: Flutter 3.44 or newer, Xcode 27 for iOS (minimum iOS 15),
Android SDK 37 for Android.

To see the app with data in it, open **Profile → Demo data**. That adds 30
days of sample check-ins and can be switched off again without touching your
own entries.

## Test

```sh
flutter analyze
flutter test
```

- `test/pattern_calculator_test.dart`: streaks, trends and pattern insights.
- `test/entry_saving_test.dart`: saving to Hive on disk and through the app
  state.
- `test/app_flow_test.dart`: the real app end to end (splash, welcome
  pages, check-in, save, reflection, paywall) and every tab and welcome page
  at 360x640, 430x932 and 820x1180. Any layout overflow fails these.

## Where things are

```
lib/
  main.dart
  app/        router, page transitions, theme, design tokens
  core/       motion constants, haptics, the character (core/face), shared widgets
  data/       models, Hive repositories, pattern calculator, demo data, notifications
  features/   splash, onboarding, home, checkin, reflection, insights, history, profile, shell, debug
```

Good places to start reading:

- `core/face/` draws the character. `face_params.dart` holds one set of
  numbers per mood, including how that mood moves while idle (bounce, sway,
  jitter, drip); `mood_face_painter.dart` turns them into a picture;
  `mood_face.dart` morphs between moods on a spring and adds blinking,
  breathing and wandering eyes.
- `core/widgets/doodles.dart` is the motion-graphics layer: the flat shapes
  that float around a character and change with its mood, plus the ring
  pulse and burst lines.
- `core/motion.dart` has the spring and the four durations used everywhere.
- `features/splash/splash_screen.dart` is the logo animation, written as
  one timeline in milliseconds at the top of the file.
- `features/onboarding/` holds the welcome pages. `intro_flow.dart` stacks
  the splash on top of them, `onboarding_screen.dart` is the pager and its
  moving background, `onboarding_scenes.dart` has the animated scene for
  each page.
- `features/checkin/checkin_screen.dart` is the signature screen.
- `data/pattern_calculator.dart` is pure Dart, no Flutter or storage.

## Things worth knowing

- **The splash and welcome pages play at every launch**, not only the first
  one. Nothing records that they have been seen. The last page is filled in
  with the saved name and reminder, and "Skip" goes straight to Home. A tap
  skips the splash. The native launch screens use the splash's background
  colour (`SplashScreen.background`), so change all three together: the
  constant, `ios/Runner/Base.lproj/LaunchScreen.storyboard` and
  `android/app/src/main/res/values/colors.xml`.
- **Premium is a mock.** The paywall waits a moment and switches a flag.
  There is no store or billing code.
- **Fonts are bundled.** Plus Jakarta Sans lives in `assets/google_fonts/`
  and runtime fetching is turned off, so the app works offline.
- **Face lab.** Profile → Face lab previews every mood, the morph and the
  celebration.
- **Jump to a screen while developing** (debug builds only):

  ```sh
  flutter run --dart-define=MOODFLOW_START=/debug/faces
  ```

  This opens that route directly instead of the splash. Other routes:
  `/` (Home), `/checkin`, `/history`, `/insights`, `/profile`.
- **Reduce motion.** With the system setting on, springs, parallax, confetti
  and idle animations are skipped; screens change with a short fade, and the
  splash is a still logo that fades out.
