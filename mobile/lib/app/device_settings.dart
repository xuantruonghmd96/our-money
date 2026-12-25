import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeKey = 'device.theme';
const _languageKey = 'device.language';

class DevicePreferences {
  const DevicePreferences({
    this.theme = ThemeMode.system,
    this.locale = const Locale('en'),
  });

  final ThemeMode theme;
  final Locale locale;

  static Future<DevicePreferences> load(SharedPreferencesAsync storage) async {
    final [theme, language] = await Future.wait([
      storage.getString(_themeKey),
      storage.getString(_languageKey),
    ]);
    return DevicePreferences(
      theme: ThemeMode.values.asNameMap()[theme] ?? ThemeMode.system,
      locale: Locale(language == 'vi' ? 'vi' : 'en'),
    );
  }
}

final preferencesStorageProvider = Provider((ref) => SharedPreferencesAsync());
final initialPreferencesProvider = Provider((ref) => const DevicePreferences());

final deviceSettingsProvider =
    NotifierProvider<DeviceSettings, DevicePreferences>(DeviceSettings.new);

class DeviceSettings extends Notifier<DevicePreferences> {
  @override
  DevicePreferences build() => ref.watch(initialPreferencesProvider);

  Future<void> setTheme(ThemeMode theme) async {
    await ref.read(preferencesStorageProvider).setString(_themeKey, theme.name);
    state = DevicePreferences(theme: theme, locale: state.locale);
  }

  Future<void> setLocale(Locale locale) async {
    await ref
        .read(preferencesStorageProvider)
        .setString(_languageKey, locale.languageCode);
    state = DevicePreferences(theme: state.theme, locale: locale);
  }
}
