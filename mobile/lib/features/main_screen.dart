import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../features/providers.dart';
import 'chats/screens/chats_screen.dart';
import 'settings/settings_screen.dart';
import 'profile/screens/profile_screen.dart';
import 'contacts/contacts_screen.dart';
import '../core/theme/app_theme.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});
  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _tab = 0;

  static const _tabs = [0, 1, 2, 3];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s      = S.of(context);

    final screens = [
      const ChatsScreen(),
      const ContactsScreen(),
      const SettingsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        indicatorColor: AppColors.primary.withOpacity(0.15),
        destinations: [
          NavigationDestination(
            icon:         const Icon(Icons.chat_bubble_outline),
            selectedIcon: const Icon(Icons.chat_bubble, color: AppColors.primary),
            label:        s.isRu ? '\u0427\u0430\u0442\u044b' : 'Chats',
          ),
          NavigationDestination(
            icon:         const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people, color: AppColors.primary),
            label:        s.isRu ? '\u041a\u043e\u043d\u0442\u0430\u043a\u0442\u044b' : 'Contacts',
          ),
          NavigationDestination(
            icon:         const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings, color: AppColors.primary),
            label:        s.isRu ? '\u041d\u0430\u0441\u0442\u0440\u043e\u0439\u043a\u0438' : 'Settings',
          ),
          NavigationDestination(
            icon:         const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person, color: AppColors.primary),
            label:        s.isRu ? '\u041f\u0440\u043e\u0444\u0438\u043b\u044c' : 'Profile',
          ),
        ],
      ),
    );
  }
}
