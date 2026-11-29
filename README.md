# MoodFlow

An animated mood journal built with Flutter: daily check-ins, guided
reflections and insights into your patterns. Everything is stored on the
device. The full brief is in [SPEC.md](SPEC.md).

<table><tr><td align="center"><img src="docs/screenshots/01-splash.png" width="200" alt="Splash screen with the MoodFlow logo"><br><sub>Splash</sub></td><td align="center"><img src="docs/screenshots/06-home.png" width="200" alt="Home screen"><br><sub>Home</sub></td><td align="center"><img src="docs/screenshots/14-checkin.png" width="200" alt="Check-in screen"><br><sub>Check-in</sub></td><td align="center"><img src="docs/screenshots/10-insights.png" width="200" alt="Insights screen"><br><sub>Insights</sub></td></tr></table>

## What it does

- **Daily check-in.** Swipe through seven moods, each with its own animated
  face, then add energy, activities and people if you want to.
- **Guided reflections.** Short sets of questions for gratitude, stress,
  sleep and more, with optional tags.
- **History.** A calendar with one face per day; tap a day to read it back.
- **Insights.** Average mood, streaks, a trend line, the mood mix, patterns
  by time of day and a year in pixels.
- **Private by design.** Entries live in a local Hive database on the phone.
  The app has no account, no server, no analytics and makes no network
  requests; the reminder is a local notification.
- **Light and dark**, with reduced motion respected throughout.

## A walk through the app

Every picture below is taken from the running app on an iPhone simulator by
the script in [Retaking the screenshots](#retaking-the-screenshots). They
use the built-in demo data, not anyone's real journal.

### 1. First launch

The logo animation plays, then four welcome pages introduce the app. The
last one asks for a name and an optional daily reminder; both can be
skipped and changed later.

<table><tr><td align="center"><img src="docs/screenshots/01-splash.png" width="200" alt="Splash screen"><br><sub>Splash</sub></td><td align="center"><img src="docs/screenshots/02-welcome-moods.png" width="200" alt="Welcome page: every feeling gets a face"><br><sub>Seven moods</sub></td><td align="center"><img src="docs/screenshots/03-welcome-reflect.png" width="200" alt="Welcome page: a minute to think it through"><br><sub>Reflections</sub></td><td align="center"><img src="docs/screenshots/04-welcome-insights.png" width="200" alt="Welcome page: see what moves your mood"><br><sub>Insights</sub></td><td align="center"><img src="docs/screenshots/05-welcome-yours.png" width="200" alt="Welcome page: name and reminder"><br><sub>Name and reminder</sub></td></tr></table>

### 2. Home

The day starts here: the check-in card, reflections picked for you, the
week so far with the current streak, and the most popular reflections.
The **+** button in the nav bar starts a check-in from any tab.

<table><tr><td align="center"><img src="docs/screenshots/06-home.png" width="200" alt="Home screen, top"><br><sub>Home</sub></td><td align="center"><img src="docs/screenshots/07-home-reflections.png" width="200" alt="Home screen, scrolled to the week and reflections"><br><sub>This week and reflections</sub></td><td align="center"><img src="docs/screenshots/19-search.png" width="200" alt="Search screen listing reflections"><br><sub>Search</sub></td></tr></table>

### 3. Check-in

1. Swipe the face left or right until it matches the mood.
2. Tap **Choose your mood** to add energy, activities and people (all
   optional).
3. **Save check-in.** The streak updates and a short celebration plays.
4. A reflection that fits the mood opens: write a few words, add tags, or
   skip it.

<table><tr><td align="center"><img src="docs/screenshots/14-checkin.png" width="200" alt="Check-in screen with the Okay face"><br><sub>Pick a mood</sub></td><td align="center"><img src="docs/screenshots/15-checkin-details.png" width="200" alt="Check-in details sheet with activities"><br><sub>Add details</sub></td><td align="center"><img src="docs/screenshots/16-checkin-saved.png" width="200" alt="Check-in saved with a one day streak"><br><sub>Saved</sub></td><td align="center"><img src="docs/screenshots/17-reflection.png" width="200" alt="Reflection question with tags"><br><sub>Reflect</sub></td></tr></table>

### 4. History

A month at a glance, one face per day, with the entries listed below.
Tapping a day opens everything recorded on it; an entry can be deleted
there.

<table><tr><td align="center"><img src="docs/screenshots/08-history.png" width="200" alt="History calendar for November 2026"><br><sub>Calendar</sub></td><td align="center"><img src="docs/screenshots/09-day-detail.png" width="200" alt="Day detail for Thursday 26 November"><br><sub>One day</sub></td></tr></table>

### 5. Insights

Average mood, number of check-ins and streak for the week or month, the
mood trend, the mood mix, the best day of the week and how mood changes
through the day. The month view and the year in pixels are premium.

<table><tr><td align="center"><img src="docs/screenshots/10-insights.png" width="200" alt="Insights with the mood trend and mood mix"><br><sub>Trend and mix</sub></td><td align="center"><img src="docs/screenshots/11-insights-patterns.png" width="200" alt="Insights patterns and the locked year in pixels"><br><sub>Patterns and year in pixels</sub></td></tr></table>

### 6. Profile and settings

Name, totals, the daily reminder and its time, the theme (system, light or
dark), haptics, demo data, the face lab and **Erase all data**.

<table><tr><td align="center"><img src="docs/screenshots/12-profile.png" width="200" alt="Profile screen"><br><sub>Profile</sub></td><td align="center"><img src="docs/screenshots/13-profile-settings.png" width="200" alt="Profile settings"><br><sub>Settings</sub></td><td align="center"><img src="docs/screenshots/20-face-lab.png" width="200" alt="Face lab previewing every mood"><br><sub>Face lab</sub></td></tr></table>

### 7. Premium

Locked reflections, the month view, the year in pixels and export open the
paywall. **It is a mock**: "Start free trial" waits a moment and switches a
flag. There is no store, billing or payment code, and nothing is charged.

<table><tr><td align="center"><img src="docs/screenshots/18-premium.png" width="200" alt="MoodFlow Premium paywall sheet"><br><sub>Paywall</sub></td></tr></table>

### 8. Dark mode

<table><tr><td align="center"><img src="docs/screenshots/21-dark-home.png" width="200" alt="Home screen in dark mode"><br><sub>Home</sub></td><td align="center"><img src="docs/screenshots/22-dark-insights.png" width="200" alt="Insights in dark mode"><br><sub>Insights</sub></td></tr></table>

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

## Retaking the screenshots

```sh
xcrun simctl list devices booted          # find the simulator's UDID
sh tool/take_screenshots.sh <simulator-udid>
```

This runs `integration_test/screenshots_test.dart`, which walks through the
app with in-memory demo data and saves each screen to `docs/screenshots/`.
It needs macOS, Xcode and a booted iOS simulator. To retake only some of
them, add a filter: `sh tool/take_screenshots.sh <udid> --name "dark mode"`.

## App icon

The icon is drawn from the character itself, so it follows any change to
the face:

```sh
flutter test tool/app_icon_test.dart && sh tool/install_app_icon.sh
```

## Where things are

```
lib/
  main.dart
  app/        router, page transitions, theme, design tokens
  core/       motion constants, haptics, the character (core/face), shared widgets
  data/       models, Hive repositories, pattern calculator, demo data, notifications
  features/   splash, onboarding, home, checkin, reflection, insights, history, profile, shell, debug
integration_test/   the screenshot tour
tool/               app icon and screenshot scripts
docs/screenshots/   the pictures in this README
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
