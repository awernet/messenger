import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s      = S.of(context);
    final locale = ref.watch(localeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user   = ref.watch(authProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.settings),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () {}),
        ],
      ),
      body: ListView(
        children: [
          // Profile header
          _ProfileTile(
            name:     user?.displayName ?? '',
            username: user?.username    ?? '',
            onTap:    () {},
          ),

          const SizedBox(height: 8),

          // Main settings
          _Section(children: [
            _SettingsTile(
              icon:  Icons.notifications_outlined,
              color: Colors.red,
              title: s.isRu ? '\u0423\u0432\u0435\u0434\u043e\u043c\u043b\u0435\u043d\u0438\u044f' : 'Notifications',
              subtitle: s.isRu ? '\u0417\u0432\u0443\u043a\u0438, \u0432\u0438\u0431\u0440\u0430\u0446\u0438\u044f' : 'Sounds, vibration',
              onTap: () {},
            ),
            _SettingsTile(
              icon:  Icons.lock_outline,
              color: Colors.grey,
              title: s.isRu ? '\u041a\u043e\u043d\u0444\u0438\u0434\u0435\u043d\u0446\u0438\u0430\u043b\u044c\u043d\u043e\u0441\u0442\u044c' : 'Privacy',
              subtitle: s.isRu ? '\u0411\u0435\u0437\u043e\u043f\u0430\u0441\u043d\u043e\u0441\u0442\u044c' : 'Security',
              onTap: () {},
            ),
            _SettingsTile(
              icon:  Icons.palette_outlined,
              color: Colors.blue,
              title: s.theme,
              subtitle: Theme.of(context).brightness == Brightness.dark ? s.dark : s.light,
              onTap: () => _showThemeDialog(context, ref),
            ),
          ]),

          const SizedBox(height: 8),

          // Language
          _Section(children: [
            _SettingsTile(
              icon:  Icons.language,
              color: Colors.purple,
              title: s.language,
              subtitle: locale.languageCode == 'ru' ? s.russian : s.english,
              onTap: () => _showLanguageDialog(context, ref),
            ),
          ]),

          const SizedBox(height: 8),

          // Logout
          _Section(children: [
            _SettingsTile(
              icon:  Icons.logout,
              color: Colors.red,
              title: s.logout,
              titleColor: Colors.red,
              onTap: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ]),

          const SizedBox(height: 16),
          Center(
            child: Text(
              'Messenger v1.0.3',
              style: TextStyle(
                fontSize: 13,
                color: isDark ? AppColors.darkTextSec : AppColors.lightTextSec,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _showThemeDialog(BuildContext context, WidgetRef ref) {
    final isDark = ref.read(themeModeProvider);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.of(context).theme),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          RadioListTile<bool>(
            title: Text(S.of(context).light),
            value: false,
            groupValue: isDark,
            onChanged: (v) {
              ref.read(themeModeProvider.notifier).toggle();
              Navigator.pop(context);
            },
          ),
          RadioListTile<bool>(
            title: Text(S.of(context).dark),
            value: true,
            groupValue: isDark,
            onChanged: (v) {
              ref.read(themeModeProvider.notifier).toggle();
              Navigator.pop(context);
            },
          ),
        ]),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.of(context).language),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          RadioListTile<String>(
            title: Text(S.of(context).russian),
            value: 'ru',
            groupValue: ref.read(localeProvider).languageCode,
            onChanged: (v) {
              ref.read(localeProvider.notifier).setLocale(const Locale('ru'));
              Navigator.pop(context);
            },
          ),
          RadioListTile<String>(
            title: Text(S.of(context).english),
            value: 'en',
            groupValue: ref.read(localeProvider).languageCode,
            onChanged: (v) {
              ref.read(localeProvider.notifier).setLocale(const Locale('en'));
              Navigator.pop(context);
            },
          ),
        ]),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final String   name;
  final String   username;
  final VoidCallback onTap;
  const _ProfileTile({required this.name, required this.username, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? AppColors.darkSurface : Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.primary,
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : '?',
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
        title:    Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        subtitle: Text('@$username', style: const TextStyle(color: AppColors.primary)),
        trailing: const Icon(Icons.chevron_right),
        onTap:    onTap,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final List<Widget> children;
  const _Section({required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? AppColors.darkSurface : Colors.white,
      child: Column(
        children: children.map((child) {
          final idx = children.indexOf(child);
          return Column(children: [
            child,
            if (idx < children.length - 1)
              const Divider(height: 1, indent: 60),
          ]);
        }).toList(),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData  icon;
  final Color     color;
  final String    title;
  final String?   subtitle;
  final Color?    titleColor;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(
          color:        color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
      title:    Text(title, style: TextStyle(color: titleColor, fontWeight: FontWeight.w500)),
      subtitle: subtitle != null ? Text(subtitle!, style: const TextStyle(fontSize: 12)) : null,
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap:    onTap,
    );
  }
}
