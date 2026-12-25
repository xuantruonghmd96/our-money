import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/design_tokens.g.dart';
import 'app/device_settings.dart';
import 'app/shell.dart';
import 'app/sign_in_page.dart';
import 'app/theme.dart';
import 'auth/google_account.dart';
import 'auth/session_api.dart';
import 'auth/session_controller.dart';
import 'auth/session_storage.dart';
import 'data/database.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesAsync();
  final preferences = await DevicePreferences.load(storage);
  final directory = await getApplicationDocumentsDirectory();
  final appVersion = await const MethodChannel('our_money/app')
      .invokeMethod<int>('versionCode');
  final session = SessionController(
    api: SessionApi(
      const String.fromEnvironment(
        'OUR_MONEY_API_URL',
        defaultValue: 'https://om.ap.vn',
      ),
    ),
    storage: const KeystoreSessionStorage(),
    google: AndroidGoogleAccount(),
    openDatabase: (id) async => MoneyDatabase.forAccount(id),
    deleteDatabase: (id) => MoneyDatabase.deleteAccountFiles(id, directory),
    appVersion: appVersion!,
  );
  runApp(
    ProviderScope(
      overrides: [
        preferencesStorageProvider.overrideWithValue(storage),
        initialPreferencesProvider.overrideWithValue(preferences),
        sessionControllerProvider.overrideWith((_) => session),
      ],
      child: const OurMoneyApp(),
    ),
  );
  unawaited(session.restore());
}

class OurMoneyApp extends ConsumerWidget {
  const OurMoneyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(deviceSettingsProvider);
    final session = ref.watch(sessionControllerProvider);
    return MaterialApp(
      key: ValueKey(session?.engine),
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      builder: (context, child) {
        final theme = Theme.of(context);
        final tokens = theme.extension<MoneyTokens>()!;
        final navColor = tokens.nav;
        final wiping =
            session != null && session.engine != null && session.signingOut;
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
          child: wiping
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ExcludeFocus(child: ExcludeSemantics(child: child!)),
                    ModalBarrier(
                      dismissible: false,
                      color: tokens.band.withValues(alpha: .85),
                    ),
                    Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: AppLocalizations.of(context)!
                            .signingOut,
                      ),
                    ),
                  ],
                )
              : child!,
        );
      },
      home: session == null || session.engine != null
          ? const AppShell()
          : SignInPage(session: session),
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
