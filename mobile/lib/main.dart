import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/design_tokens.g.dart';
import 'app/device_settings.dart';
import 'app/shell.dart';
import 'app/theme.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesAsync();
  final preferences = await DevicePreferences.load(storage);
  runApp(
    ProviderScope(
      overrides: [
        preferencesStorageProvider.overrideWithValue(storage),
        initialPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const OurMoneyApp(),
    ),
  );
}

class OurMoneyApp extends ConsumerWidget {
  const OurMoneyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(deviceSettingsProvider);
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      builder: (context, child) {
        final theme = Theme.of(context);
        final navColor = theme.extension<MoneyTokens>()!.nav;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            systemNavigationBarColor: navColor,
            systemNavigationBarDividerColor: navColor,
            systemNavigationBarIconBrightness:
                theme.brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        );
      },
      home: const AppShell(),
      theme: moneyTheme(Brightness.light),
      darkTheme: moneyTheme(Brightness.dark),
      themeMode: settings.theme,
      locale: settings.locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
