import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:moodflow/app/app.dart';
import 'package:moodflow/app/router.dart';
import 'package:moodflow/core/face/mood_face.dart';
import 'package:moodflow/data/entry_repository.dart';
import 'package:moodflow/data/models/mood_type.dart';
import 'package:moodflow/data/notification_service.dart';
import 'package:moodflow/data/providers.dart';
import 'package:moodflow/data/settings_repository.dart';
import 'package:moodflow/features/home/hero_card.dart';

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
}
