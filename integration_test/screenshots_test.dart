// A tour of the real app that takes the screenshots shown in the README.
//
// Run it with `sh tool/take_screenshots.sh <simulator-udid>`. Each `shot`
// asks tool/screenshot_server.py, running on the Mac, to photograph the
// simulator, so the pictures include the status bar and the device corners.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:moodflow/app/app.dart';
import 'package:moodflow/app/router.dart';
import 'package:moodflow/data/entry_repository.dart';
import 'package:moodflow/data/notification_service.dart';
import 'package:moodflow/data/providers.dart';
import 'package:moodflow/data/seed_data.dart';
import 'package:moodflow/data/settings_repository.dart';
import 'package:moodflow/features/home/hero_card.dart';

/// Saturday 28 November 2026, 3 PM. Fixed, so the pictures do not change
/// from one run to the next.
final now = DateTime(2026, 11, 28, 15);

/// The app with in-memory storage, so the tour never touches real entries.
Widget app({
  bool demoData = false,
  AppSettings settings = const AppSettings(name: 'Zain'),
  String start = Routes.home,
}) {
  return ProviderScope(
    // A new key each time, so every part of the tour starts from scratch.
    key: UniqueKey(),
    overrides: [
      initialLocationProvider.overrideWithValue(start),
      entryRepositoryProvider.overrideWithValue(
        MemoryEntryRepository(demoData ? SeedData.generate(now: now) : const []),
      ),
      settingsRepositoryProvider.overrideWithValue(
        MemorySettingsRepository(settings),
      ),
      notificationServiceProvider.overrideWithValue(
        const NoopNotificationService(),
      ),
      gyroscopeProvider.overrideWithValue(const Stream.empty()),
      clockProvider.overrideWithValue(() => now),
    ],
    child: const MoodFlowApp(),
  );
}

const demoSettings = AppSettings(name: 'Zain', seedData: true);

/// Lets the app run for [ms] milliseconds. The idle faces never stop moving,
/// so `pumpAndSettle` cannot be used.
Future<void> run(WidgetTester tester, [int ms = 1000]) async {
  for (var elapsed = 0; elapsed < ms; elapsed += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> reveal(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await run(tester, 600);
}

Future<void> shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.runAsync(() async {
    final client = HttpClient();
    final request = await client.getUrl(
      Uri.parse('http://127.0.0.1:8765/shot?name=$name'),
    );
    final response = await request.close();
    await response.drain<void>();
    client.close();
    expect(response.statusCode, 200);
  });
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Keep drawing between pumps, as the app does for a person.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('splash and welcome pages', (tester) async {
    await tester.pumpWidget(
      app(
        start: Routes.welcome,
        settings: const AppSettings(name: 'Zain', reminderMinutes: 7 * 60 + 30),
      ),
    );
    // Taking a picture needs about a second, and the splash keeps playing.
    await run(tester, 550);
    await shot(tester, '01-splash');
    await run(tester, 3600);

    await shot(tester, '02-welcome-moods');
    await tester.tap(find.text('Continue'));
    await run(tester, 4000);
    await shot(tester, '03-welcome-reflect');
    await tester.tap(find.text('Continue'));
    await run(tester, 2500);
    await shot(tester, '04-welcome-insights');
    await tester.tap(find.text('Continue'));
    await run(tester, 2500);
    await shot(tester, '05-welcome-yours');
  });

  testWidgets('the four tabs, with demo data', (tester) async {
    await tester.pumpWidget(app(demoData: true, settings: demoSettings));
    await run(tester, 2500);
    await shot(tester, '06-home');
    await reveal(tester, find.text('Bright side'));
    await shot(tester, '07-home-reflections');

    await tester.tap(find.bySemanticsLabel('History'));
    await run(tester, 2500);
    await shot(tester, '08-history');

    await tester.tap(find.bySemanticsLabel('Insights'));
    await run(tester, 3000);
    await shot(tester, '10-insights');
    await reveal(tester, find.text('YEAR IN PIXELS'));
    await shot(tester, '11-insights-patterns');

    await tester.tap(find.bySemanticsLabel('Profile'));
    await run(tester, 2500);
    await shot(tester, '12-profile');
    await reveal(tester, find.text('Face lab'));
    await shot(tester, '13-profile-settings');
  });

  testWidgets('one day in detail', (tester) async {
    await tester.pumpWidget(
      app(demoData: true, settings: demoSettings, start: Routes.history),
    );
    await run(tester, 2500);
    await tester.tap(find.textContaining('Thu, 26 Nov'));
    await run(tester, 2500);
    await shot(tester, '09-day-detail');
  });

  testWidgets('check-in, then the reflection', (tester) async {
    await tester.pumpWidget(app());
    await run(tester, 2000);

    await tester.tap(find.bySemanticsLabel('New check-in'));
    await run(tester, 2000);
    await shot(tester, '14-checkin');

    await tester.tap(find.text('Choose your mood'));
    await run(tester, 1200);
    await tester.tap(find.text('Great'));
    await run(tester, 800);
    await tester.tap(find.text('Energy'));
    await run(tester, 800);
    await tester.tap(find.text('Lively'));
    await tester.tap(find.text('Activities'));
    await run(tester, 800);
    await tester.tap(find.text('Exercise'));
    await tester.tap(find.text('Music'));
    await run(tester, 800);
    await shot(tester, '15-checkin-details');

    await tester.tap(find.text('People'));
    await run(tester, 800);
    await tester.tap(find.text('Friends'));
    await run(tester, 400);
    await tester.tap(find.text('Save check-in'));
    await run(tester, 1500);
    await shot(tester, '16-checkin-saved');

    // The celebration plays, then the reflection opens by itself.
    for (var waited = 0; waited < 12000; waited += 500) {
      if (find.text('What made you feel this way?').evaluate().isNotEmpty) break;
      await run(tester, 500);
    }
    await run(tester, 1200);
    await tester.enterText(find.byType(TextField), 'A long run with friends');
    await tester.tap(find.text('#health'));
    await run(tester, 800);
    await shot(tester, '17-reflection');
  });

  testWidgets('premium', (tester) async {
    await tester.pumpWidget(app(demoData: true, settings: demoSettings));
    await run(tester, 2000);
    await tester.dragUntilVisible(
      find.text('Sleep'),
      find.byType(ListView),
      const Offset(-120, 0),
    );
    await run(tester, 800);
    await tester.tap(find.text('Sleep'));
    await run(tester, 2500);
    await shot(tester, '18-premium');
  });

  testWidgets('search', (tester) async {
    await tester.pumpWidget(
      app(demoData: true, settings: demoSettings, start: Routes.search),
    );
    await run(tester, 2500);
    await shot(tester, '19-search');
  });

  testWidgets('face lab', (tester) async {
    await tester.pumpWidget(app(start: Routes.faces));
    await run(tester, 2500);
    await shot(tester, '20-face-lab');
  });

  testWidgets('dark mode', (tester) async {
    await tester.pumpWidget(
      app(
        demoData: true,
        settings: const AppSettings(
          name: 'Zain',
          seedData: true,
          themeMode: ThemeMode.dark,
        ),
      ),
    );
    await run(tester, 2500);
    await shot(tester, '21-dark-home');
    await tester.tap(find.bySemanticsLabel('Insights'));
    await run(tester, 3000);
    await shot(tester, '22-dark-insights');
  });
}
