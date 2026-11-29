# MoodFlow — Animated Mood Journal (Flutter)

## 1. Goal
Build a mood journal app with daily check-ins, guided reflections, and
insights into emotional patterns. Freemium model. The UI must feel premium:
smooth 60fps motion, playful characters, spring physics, haptics.

Visual reference: `reference/ui.png` (style only — colors, layout, spacing).
Do NOT copy its illustrations. Draw all characters in code (CustomPainter).

## 2. Tech stack
- Flutter (latest stable), Dart 3, Material 3, null-safe
- State: flutter_riverpod
- Routing: go_router (with custom page transitions)
- Local storage: hive (offline-first, no backend in v1)
- Animation: flutter_animate + built-in AnimationController/Tween/Hero
- Charts: fl_chart
- Extras: google_fonts, sensors_plus (tilt), flutter_local_notifications,
  confetti, lottie (optional)
- Add packages with `flutter pub add <name>` so the latest versions are used.
  Do not hardcode version numbers from memory.

## 3. Design tokens
| Token | Value | Use |
|---|---|---|
| bg | #FFFFFF | main background |
| surface | #F4F4FA | cards, tiles |
| ink | #14142B | text, dark cards, nav bar |
| primary | #6C5CE7 | FAB, active icons, links |
| coral | #F0876B | check-in screen background |
| sun | #F5D547 | highlights, CTA text on dark |
| badge | #FF8A3D | notification dot |
| muted | #9A9AB0 | secondary text, labels |

- Font: Plus Jakarta Sans. Greeting 28 (regular + bold name), section labels
  11 uppercase with letter-spacing 1.2, body 14.
- Radius: cards 24, tiles 20, pills 999, sheets 32 (top corners).
- Spacing grid: 4 / 8 / 16 / 24.
- Shadows: soft only (blur 24, y 8, 8% ink). No hard borders.
- Tags: small black pill with white uppercase text at tile top-left.
- Locked items: small purple lock icon at tile top-right.

### Mood palette (each mood has its own background color)
great #FFD166 · good #7BD389 · calm #8EC5FC · okay #F0876B ·
sad #7C83DB · anxious #B197FC · angry #EF6461

## 4. Screens

### 4.1 Onboarding (3 pages)
Name input, reminder time, first check-in. Characters slide in with parallax
on page swipe.

### 4.2 Home
- Top bar: app name (small caps) left, search + settings icons right.
- Greeting: "Hey, **{name}** 👋" and subtitle "How's your day going?"
- Hero card (dark ink, radius 24): "Daily check-in" title, yellow "Let's Go →"
  CTA, mood character overlapping the right edge. Card tilts in 3D with the
  gyroscope (max 8 degrees) and the character moves with deeper parallax.
- "FOR YOU": horizontal list of guided reflection tiles (Gratitude, Stress,
  Sleep, Focus). Some locked (premium).
- "THIS WEEK": 7-day mood strip (colored dots with mini faces) + streak count.
- "POPULAR NOW": 2-column grid of reflection prompts.

### 4.3 Check-in (signature screen)
- Full-bleed background in the current mood color.
- Large animated face in the upper half (see section 5).
- Text: "What are you feeling today?"
- Dark sheet peeking from the bottom: "Choose your mood →"
- Dragging the sheet up reveals a white sheet with tabs
  (Mood / Energy / Activities / People) and a grid of selectable chips.
- Horizontal swipe on the face changes mood: face morphs and background
  color lerps at the same time.
- Save button → success animation → go to Reflection.

### 4.4 Reflection
One guided question at a time (e.g. "What made you feel this way?"),
text field, optional tags. Progress dots. Skippable.

### 4.5 Insights
- Mood trend line chart (week / month toggle).
- Mood distribution donut.
- "Patterns" cards: best day of week, top mood-boosting activity,
  mood by time of day. Computed locally from entries.
- Year-in-pixels grid (premium).

### 4.6 History
Calendar month view with a colored face per day. Tap a day → entry detail
with a Hero transition from the day cell.

### 4.7 Profile and Paywall
Streak, total entries, reminder settings, theme, export. Paywall sheet:
free = check-ins, 7-day insights; premium = full insights, all reflections,
year view, export. Mock the purchase (no real billing in v1).

### 4.8 Bottom navigation
Floating dark pill (ink, radius 999, 16px margin from edges) with 5 slots:
Home, History, center purple circular "+" button (raised), Insights (with
badge dot), Profile.

## 5. Motion spec (most important section)

Global rules
- Springs over linear curves. Default: SpringDescription(mass 1,
  stiffness 300, damping 22). Fallback curve: Curves.easeOutCubic.
- Durations: micro 150ms, standard 300ms, page 450ms, hero 600ms.
- Everything animates on entry; nothing just "appears".
- Haptics: selectionClick on mood change, mediumImpact on save.
- Respect MediaQuery.disableAnimations (reduce motion).

Mood face (CustomPainter, no image assets)
- Parameters: browAngle, browHeight, eyeOpen, mouthCurve, mouthWidth,
  blush, accessory (e.g. sunglasses for "great").
- Each mood = one parameter set. Changing mood tweens all parameters
  (lerp) with a spring, so the face morphs smoothly.
- Idle loop: blink every 3–5s (random), gentle breathing scale 1.0–1.03,
  eyes follow the drag position slightly.

Screen-level motion
- Home: staggered entrance — greeting fades up, hero card scales
  0.92 → 1.0, tiles slide in from the right with 60ms stagger.
- Hero card → Check-in: container transform; the card expands to fill the
  screen while its color morphs from ink to the mood color.
- "+" button: rotates 45° and expands into the check-in screen with a
  circular reveal from its position.
- Bottom sheets: drag-follow with rubber-banding and velocity snap.
- Nav bar: active icon bounces (scale 1 → 1.25 → 1) and a small dot slides
  under it; bar hides on scroll down, returns on scroll up.
- Tiles: scale to 0.96 on press, spring back on release.
- Charts: line draws left to right (800ms), donut sweeps in, numbers
  count up.
- Save success: face jumps and smiles, confetti burst in mood colors,
  streak number flips up.
- Locked tiles: slow shimmer sweep; tapping shakes the lock, then opens
  the paywall sheet.
- Scroll: section headers get slight parallax; hero card shrinks and
  fades as it scrolls away.

## 6. Data model
```dart
class MoodEntry {
  String id; DateTime createdAt;
  MoodType mood; int energy;          // 1–5
  List<String> activities; List<String> people;
  String? note; String? reflectionPromptId;
}
```
Store in Hive. Provide a seed-data toggle (30 days of fake entries) so the
Insights screen looks good in demos.

## 7. Folder structure
```
lib/
  main.dart
  app/        (router, theme, tokens)
  core/       (motion constants, haptics, widgets: PressableScale, FloatingNav)
  features/
    onboarding/ home/ checkin/ reflection/ insights/ history/ profile/
  data/       (models, hive repository, pattern calculator)
```

## 8. Build phases
1. Project setup, theme and tokens, router, FloatingNav, empty screens.
2. MoodFace painter with all 7 moods and morphing + idle animations.
   Include a debug screen to preview each mood.
3. Check-in screen with swipe-to-change mood, sheets, and saving.
4. Home screen with tilt hero card, staggered entrance, transitions.
5. History calendar + Insights charts + pattern calculator + seed data.
6. Reflection flow, paywall, notifications, onboarding.
7. Polish pass: haptics, reduce-motion, dark mode, performance.

After each phase: run `flutter analyze` and `flutter test`, fix all issues,
then stop and summarize what was built.

## 9. Quality bar
- No jank: 60fps on a mid-range Android device. Use RepaintBoundary around
  the face and charts; avoid rebuilding whole screens during animation.
- No overflow errors on small (360x640) and large screens.
- Zero analyzer warnings.
- Widget tests for the pattern calculator and entry saving.
