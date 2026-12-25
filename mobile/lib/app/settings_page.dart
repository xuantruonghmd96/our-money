import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'device_settings.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = AppLocalizations.of(context)!;
    final preferences = ref.watch(deviceSettingsProvider);
    final settings = ref.read(deviceSettingsProvider.notifier);
    return Scaffold(
      appBar: AppBar(leadingWidth: 52, title: Text(copy.settings)),
      body: ListView(
        padding: const EdgeInsets.only(top: 8),
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.dark_mode_outlined,
                  label: copy.theme,
                  value: preferences.theme,
                  options: {
                    ThemeMode.system: copy.systemTheme,
                    ThemeMode.light: copy.lightTheme,
                    ThemeMode.dark: copy.darkTheme,
                  },
                  onSelected: settings.setTheme,
                ),
                const Divider(height: 1, thickness: 1),
                _SettingRow(
                  icon: Icons.language,
                  label: copy.language,
                  value: preferences.locale,
                  options: {
                    const Locale('en'): copy.english,
                    const Locale('vi'): copy.vietnamese,
                  },
                  onSelected: settings.setLocale,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow<T> extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final T value;
  final Map<T, String> options;
  final Future<void> Function(T) onSelected;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: value,
      position: PopupMenuPosition.under,
      onSelected: (selection) async {
        try {
          await onSelected(selection);
        } on Exception {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)!.settingsSaveFailed),
            ),
          );
        }
      },
      itemBuilder: (context) => [
        for (final option in options.entries)
          PopupMenuItem(value: option.key, child: Text(option.value)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Icon(icon, size: 24, color: muted),
              const SizedBox(width: 16),
              Expanded(
                flex: 4,
                child: Text(
                  label,
                  style: TextStyle(color: muted, fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: Text(
                  options[value]!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.expand_more, color: muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
