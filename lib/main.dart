import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app/app.dart';
import 'data/entry_repository.dart';
import 'data/providers.dart';
import 'data/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Plus Jakarta Sans ships in assets/google_fonts, so the app never needs
  // the network for fonts.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], license);
  });

  // Draw behind the system bars; each screen pads for them itself.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await Hive.initFlutter();
  final entries = await HiveEntryRepository.open();
  final settings = await HiveSettingsRepository.open();

  runApp(
    ProviderScope(
      overrides: [
        entryRepositoryProvider.overrideWithValue(entries),
        settingsRepositoryProvider.overrideWithValue(settings),
      ],
      child: const MoodFlowApp(),
    ),
  );
}
