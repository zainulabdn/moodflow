import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moodflow/app/app.dart';
import 'package:moodflow/app/router.dart';
import 'package:moodflow/core/face/mood_face.dart';
import 'package:moodflow/data/entry_repository.dart';
import 'package:moodflow/data/models/mood_entry.dart';
import 'package:moodflow/data/models/mood_type.dart';
import 'package:moodflow/data/notification_service.dart';
import 'package:moodflow/data/providers.dart';
import 'package:moodflow/data/seed_data.dart';
import 'package:moodflow/data/settings_repository.dart';
import 'package:moodflow/features/home/hero_card.dart';
import 'package:moodflow/features/splash/splash_screen.dart';

/// Saturday 28 November 2026, 3 PM.
final now = DateTime(2026, 11, 28, 15);

/// A notification system whose permission prompt never comes back, as seen
/// on an iOS simulator.
class SilentNotifications implements NotificationService {
  int scheduled = 0;

  @override
  Future<bool> requestPermission() => Completer<bool>().future;

  @override
  Future<void> scheduleDaily(int minutesOfDay) async => scheduled++;

  @override
  Future<void> cancel() async {}
}

/// The app with in-memory storage, no sensors and no notifications.
///
/// It opens on [start]. The real app always opens on the splash
/// ([Routes.welcome]); tests of other screens start on Home instead.
Widget app({
  required EntryRepository entries,
  AppSettings settings = const AppSettings(name: 'Zain'),
  SettingsRepository? settingsRepository,
  NotificationService notifications = const NoopNotificationService(),
  String start = Routes.home,
}) {
  return ProviderScope(
    overrides: [
      initialLocationProvider.overrideWithValue(start),
      entryRepositoryProvider.overrideWithValue(entries),
      settingsRepositoryProvider.overrideWithValue(
        settingsRepository ?? MemorySettingsRepository(settings),
      ),
      notificationServiceProvider.overrideWithValue(notifications),
      gyroscopeProvider.overrideWithValue(const Stream.empty()),
      clockProvider.overrideWithValue(() => now),
    ],
    child: const MoodFlowApp(),
  );
}

/// Lets animations run for [ms] milliseconds, a frame at a time. The idle
/// faces never stop moving, so `pumpAndSettle` cannot be used.
Future<void> run(WidgetTester tester, [int ms = 1000]) async {
  for (var elapsed = 0; elapsed < ms; elapsed += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Scrolls the current tab's page until [finder] is on screen.
Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await run(tester, 300);
}

void main() {
  setUpAll(() {
    // Fonts come from assets/google_fonts; never from the network.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('check-in on a small phone: pick a mood, save, reflect', (
    tester,
  ) async {
    // The smallest size the spec asks for. Any overflow fails the test.
    useScreen(tester, const Size(360, 640));
    final entries = MemoryEntryRepository();
    await tester.pumpWidget(app(entries: entries));
    await run(tester, 1200);

    expect(find.textContaining('Zain', findRichText: true), findsOneWidget);

    // "+" opens the check-in with the circular reveal.
    await tester.tap(find.bySemanticsLabel('New check-in'));
    await run(tester);
    expect(find.text('Choose your mood'), findsOneWidget);
    expect(find.text('Okay'), findsWidgets);

    // Swiping the face to the left moves on to the next mood.
    await tester.drag(find.byType(MoodFace).first, const Offset(-140, 0));
    await run(tester);
    expect(find.text(MoodType.okay.next.label), findsWidgets);

    // Open the sheet and fill in the details.
    await tester.tap(find.text('Choose your mood'));
    await run(tester);
    await tester.tap(find.text('Great'));
    await run(tester, 600);
    await tester.tap(find.text('Energy'));
    await run(tester, 600);
    await tester.tap(find.text('Lively'));
    await tester.tap(find.text('Activities'));
    await run(tester, 600);
    await tester.tap(find.text('Exercise'));
    await tester.tap(find.text('Music'));
    await tester.tap(find.text('People'));
    await run(tester, 600);
    await tester.tap(find.text('Friends'));
    await run(tester, 300);

    await tester.tap(find.text('Save check-in'));
    await run(tester, 600);

    final saved = entries.all().single;
    expect(saved.mood, MoodType.great);
    expect(saved.energy, 4);
    expect(saved.activities, ['Exercise', 'Music']);
    expect(saved.people, ['Friends']);
    expect(saved.createdAt, now);
    expect(find.text('Check-in saved'), findsOneWidget);

    // The celebration plays (the streak flips from 0 to 1), then the
    // reflection opens on its own.
    await run(tester, 1500);
    expect(find.text('1'), findsOneWidget);
    await run(tester, 3000);
    expect(find.text('What made you feel this way?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'A long run with friends');
    await tester.tap(find.text('#health'));
    await tester.tap(find.text('Next'));
    await run(tester, 800);
    // Second question: skip it.
    await tester.tap(find.text('Skip'));
    await run(tester, 800);
    expect(find.text('Reflection saved'), findsOneWidget);

    final reflected = entries.all().single;
    expect(
      reflected.note,
      'Q: What made you feel this way?\nA long run with friends',
    );
    expect(reflected.tags, ['health']);
    expect(reflected.reflectionPromptId, 'checkin');

    await tester.tap(find.text('Done'));
    await run(tester, 1200);
    // Back on Home, which now knows about today's check-in.
    expect(find.text('Today: great'), findsOneWidget);
  });

  for (final size in const [Size(360, 640), Size(430, 932), Size(820, 1180)]) {
    testWidgets('every tab lays out without overflow at $size', (tester) async {
      useScreen(tester, size);
      final entries = MemoryEntryRepository(SeedData.generate(now: now));
      await tester.pumpWidget(
        app(
          entries: entries,
          settings: const AppSettings(
            name: 'A rather long first name',
            seedData: true,
          ),
        ),
      );
      await run(tester, 1500);

      // Home, top to bottom.
      expect(find.text('FOR YOU'), findsOneWidget);
      await reveal(tester, find.text('POPULAR NOW'));
      await reveal(tester, find.text('Bright side'));

      await tester.tap(find.bySemanticsLabel('History'));
      await run(tester, 1500);
      expect(find.text('November 2026'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Previous month'));
      await run(tester, 1200);
      expect(find.text('October 2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Insights'));
      await run(tester, 2000);
      expect(find.text('Mood trend'), findsOneWidget);
      await reveal(tester, find.text('PATTERNS'));
      await reveal(tester, find.text('YEAR IN PIXELS'));
      await reveal(tester, find.text('Unlock your year'));

      await tester.tap(find.bySemanticsLabel('Profile'));
      await run(tester, 1500);
      expect(find.text('A rather long first name'), findsOneWidget);
      await reveal(tester, find.text('Erase all data'));
    });
  }

  testWidgets('locked reflection opens the paywall; buying unlocks it', (
    tester,
  ) async {
    useScreen(tester, const Size(360, 640));
    await tester.pumpWidget(app(entries: MemoryEntryRepository()));
    await run(tester, 1500);

    // Sleep is a premium reflection.
    await tester.dragUntilVisible(
      find.text('Sleep'),
      find.byType(ListView),
      const Offset(-120, 0),
    );
    await run(tester, 600);
    await tester.tap(find.text('Sleep'));
    // The lock shakes first, then the sheet comes up.
    await run(tester, 1500);
    expect(find.text('MoodFlow Premium'), findsOneWidget);

    await tester.tap(find.text('Start free trial'));
    await run(tester, 1200);
    expect(find.text('Welcome to Premium'), findsOneWidget);

    // The sheet closes by itself and the reflection opens.
    await run(tester, 2500);
    expect(find.text('What is still on your mind from today?'), findsOneWidget);
  });

  testWidgets('with reduce motion on, the check-in still works end to end', (
    tester,
  ) async {
    useScreen(tester, const Size(360, 640));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final entries = MemoryEntryRepository();
    await tester.pumpWidget(app(entries: entries));
    await run(tester, 400);

    await tester.tap(find.bySemanticsLabel('New check-in'));
    await run(tester, 400);
    expect(find.text('Choose your mood'), findsOneWidget);

    // The mood still changes on a swipe, just without the spring.
    await tester.drag(find.byType(MoodFace).first, const Offset(140, 0));
    await run(tester, 300);
    expect(find.text(MoodType.okay.previous.label), findsWidgets);

    await tester.tap(find.text('Choose your mood'));
    await run(tester, 400);
    await tester.tap(find.text('Save check-in'));
    await run(tester, 400);
    expect(entries.all().single.mood, MoodType.okay.previous);
    expect(find.text('Check-in saved'), findsOneWidget);

    // The result stays on screen for its full time, then moves on.
    await run(tester, 3400);
    expect(find.text('What helped you feel settled today?'), findsNothing);
    expect(find.text('What made you feel this way?'), findsOneWidget);
  });

  group('splash and welcome pages', () {
    /// Plays the splash to its end.
    Future<void> pastSplash(WidgetTester tester) async {
      expect(find.byType(SplashScreen), findsOneWidget);
      await run(tester, 3400);
      expect(find.byType(SplashScreen), findsNothing);
    }

    Future<void> next(WidgetTester tester) async {
      await tester.tap(find.text('Continue'));
      await run(tester, 1500);
    }

    for (final size in const [
      Size(360, 640),
      Size(430, 932),
      Size(820, 1180),
    ]) {
      testWidgets('every launch plays them, also for a returning user, '
          'at $size', (tester) async {
        useScreen(tester, size);
        final settings = MemorySettingsRepository(
          const AppSettings(name: 'Zain', reminderMinutes: 7 * 60 + 30),
        );
        await tester.pumpWidget(
          app(
            entries: MemoryEntryRepository(),
            settingsRepository: settings,
            start: Routes.welcome,
          ),
        );
        await tester.pump();
        expect(find.bySemanticsLabel('MoodFlow'), findsOneWidget);
        await pastSplash(tester);

        expect(find.bySemanticsLabel(RegExp('Every feeling')), findsOneWidget);
        // The character changes mood by itself.
        expect(find.text('Great'), findsOneWidget);
        await run(tester, 2000);
        expect(find.text('Good'), findsOneWidget);

        await next(tester);
        expect(
          find.bySemanticsLabel(RegExp('think it through')),
          findsOneWidget,
        );
        // Long enough for a card to be typed and dealt to the back.
        await run(tester, 4000);

        await next(tester);
        expect(
          find.bySemanticsLabel(RegExp('moves your mood')),
          findsOneWidget,
        );
        expect(find.text('7 days'), findsOneWidget);

        await next(tester);
        // The last page shows what was saved before.
        expect(
          find.bySemanticsLabel(RegExp('Good to see you, Zain')),
          findsOneWidget,
        );
        expect(find.text('Zain'), findsOneWidget);
        expect(find.text('7:30 AM'), findsOneWidget);

        await tester.tap(find.text("Start today's check-in"));
        await run(tester, 2500);
        expect(find.text('Choose your mood'), findsOneWidget);
        expect(settings.load().name, 'Zain');
      });
    }

    testWidgets('first launch: name and reminder are saved', (tester) async {
      useScreen(tester, const Size(360, 640));
      final settings = MemorySettingsRepository();
      await tester.pumpWidget(
        app(
          entries: MemoryEntryRepository(),
          settingsRepository: settings,
          start: Routes.welcome,
        ),
      );
      await pastSplash(tester);
      await next(tester);
      await next(tester);
      await next(tester);

      expect(find.bySemanticsLabel(RegExp('Make it yours')), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Zain');
      await tester.tap(find.bySemanticsLabel('Remind me every day'));
      await run(tester, 1200);

      await tester.tap(find.text("Start today's check-in"));
      await run(tester, 2500);

      expect(find.text('Choose your mood'), findsOneWidget);
      final saved = settings.load();
      expect(saved.name, 'Zain');
      // Permission was granted, so the reminder is on at the default time.
      expect(saved.reminderEnabled, isTrue);
      expect(saved.reminderMinutes, 20 * 60);
    });

    testWidgets('a tap skips the splash, and Skip goes straight to Home', (
      tester,
    ) async {
      useScreen(tester, const Size(360, 640));
      await tester.pumpWidget(
        app(entries: MemoryEntryRepository(), start: Routes.welcome),
      );
      await run(tester, 300);
      await tester.tap(find.byType(SplashScreen));
      // Only the exit is left to play.
      await run(tester, 800);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Every feeling')), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await run(tester, 2000);
      expect(find.text('FOR YOU'), findsOneWidget);
      expect(find.text('Choose your mood'), findsNothing);
    });

    testWidgets('with a check-in today the last page opens the journal', (
      tester,
    ) async {
      useScreen(tester, const Size(360, 640));
      await tester.pumpWidget(
        app(
          entries: MemoryEntryRepository([
            MoodEntry(
              id: 'today',
              createdAt: now,
              mood: MoodType.good,
              energy: 3,
            ),
          ]),
          start: Routes.welcome,
        ),
      );
      await pastSplash(tester);
      await next(tester);
      await next(tester);
      await next(tester);

      await tester.tap(find.text('Open my journal'));
      await run(tester, 2000);
      expect(find.text('FOR YOU'), findsOneWidget);
      expect(find.text('Choose your mood'), findsNothing);
    });

    testWidgets('they finish even if the permission prompt never answers', (
      tester,
    ) async {
      useScreen(tester, const Size(360, 640));
      final settings = MemorySettingsRepository();
      final notifications = SilentNotifications();
      await tester.pumpWidget(
        app(
          entries: MemoryEntryRepository(),
          settingsRepository: settings,
          notifications: notifications,
          start: Routes.welcome,
        ),
      );
      await pastSplash(tester);
      await next(tester);
      await next(tester);
      await next(tester);

      // This is where the prompt is requested.
      await tester.tap(find.bySemanticsLabel('Remind me every day'));
      await run(tester, 1200);

      // The app moves on instead of waiting for an answer.
      await tester.tap(find.text("Start today's check-in"));
      await run(tester, 2500);
      expect(find.text('Choose your mood'), findsOneWidget);
      // No answer means no reminder, rather than a reminder nobody agreed
      // to.
      expect(settings.load().reminderEnabled, isFalse);
      expect(notifications.scheduled, 0);
    });

    testWidgets('with reduce motion on they still lead into the app', (
      tester,
    ) async {
      useScreen(tester, const Size(360, 640));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        app(entries: MemoryEntryRepository(), start: Routes.welcome),
      );
      await tester.pump();
      // The finished logo is simply shown, then fades.
      expect(find.byType(SplashScreen), findsOneWidget);
      await run(tester, 1800);
      expect(find.byType(SplashScreen), findsNothing);

      await next(tester);
      await next(tester);
      await next(tester);
      await tester.tap(find.text("Start today's check-in"));
      await run(tester, 1500);
      expect(find.text('Choose your mood'), findsOneWidget);
    });
  });
}
