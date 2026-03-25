import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models.dart';
import '../../../core/l10n.dart';
import '../widgets/user_avatar.dart';
import '../widgets/search_user_sheet.dart';

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});
  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(chatsProvider.notifier).loadChats());
  }

  @override
  Widget build(BuildContext context) {
    final chatsState = ref.watch(chatsProvider);
    final authState  = ref.watch(authProvider);
    final myId       = authState.user?.id ?? '';
    final isDark     = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(S.of(context).messenger),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => const SearchUserSheet(),
            ),
          ),
        ]
      ),

      body: chatsState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : chatsState.chats.isEmpty
              ? _EmptyState(onNewChat: () => _showSearch(context))
              : RefreshIndicator(
                  onRefresh: () => ref.read(chatsProvider.notifier).loadChats(),
                  child: ListView.builder(
                    itemCount: chatsState.chats.length,
                    itemBuilder: (ctx, i) =>
                        _ChatTile(chat: chatsState.chats[i], myId: myId),
                  ),
                ),

      // FAB - new chat
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showSearch(context),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.edit, color: Colors.white),
      ),
    );
  }

  void _showSettings(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _SettingsSheet(),
    );
  }

  void _showSearch(BuildContext context) {
    showModalBottomSheet(
      context:     context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SearchUserSheet(),
    );
  }
}

class _ChatTile extends ConsumerWidget {
  final ChatModel chat;
  final String    myId;
  const _ChatTile({required this.chat, required this.myId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final other     = chat.otherMember(myId);
    final name      = chat.chatName(myId);
    final lastMsg   = chat.lastMessage;
    final hasUnread = chat.unreadCount > 0;

    String preview = '';
    if (lastMsg != null) {
      preview = lastMsg.isImage ? '[Photo]' : lastMsg.content;
    }

    String? timeStr;
    if (lastMsg != null) {
      timeStr = timeago.format(DateTime.parse(lastMsg.sentAt), locale: 'en_short');
    }

    return InkWell(
      onTap: () => context.push('/chat/${chat.id}'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          // Avatar with online dot
          Stack(children: [
            UserAvatar(user: other, name: name, size: 52),
            if (other?.isOnline == true)
              Positioned(
                bottom: 1, right: 1,
                child: Container(
                  width: 13, height: 13,
                  decoration: BoxDecoration(
                    color: AppColors.online,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark ? AppColors.darkBg : AppColors.lightBg,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(width: 12),

          // Content
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize:   15,
                      color:      isDark ? AppColors.darkText : AppColors.lightText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (timeStr != null)
                  Text(timeStr,
                    style: TextStyle(
                      fontSize: 12,
                      color:    hasUnread ? AppColors.primary : AppColors.offline,
                    )),
              ]),
              const SizedBox(height: 2),
              Row(children: [
                Expanded(
                  child: Text(preview,
                    style: TextStyle(
                      fontSize: 13,
                      color:    isDark ? AppColors.darkTextSec : AppColors.lightTextSec,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (hasUnread)
                  Container(
                    padding:    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color:        AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      chat.unreadCount > 99 ? '99+' : '${chat.unreadCount}',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
              ]),
            ],
          )),
        ]),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onNewChat;
  const _EmptyState({required this.onNewChat});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.chat_bubble_outline, size: 64, color: AppColors.offline),
        const SizedBox(height: 16),
        Text('No chats yet', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('Start a conversation', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: onNewChat,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('New Chat'),
        ),
      ]),
    );
  }
}


class _SettingsSheet extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark   = ref.watch(themeModeProvider);
    final locale   = ref.watch(localeProvider);
    final s        = S.of(context);
    final isRu     = locale.languageCode == 'ru';
    final bgColor  = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1E1E2E)
        : Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(s.settings,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),

          // Language
          Text(s.language,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _ChoiceChip(
                label: s.russian,
                selected: isRu,
                onTap: () => ref.read(localeProvider.notifier)
                    .setLocale(const Locale('ru')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoiceChip(
                label: s.english,
                selected: !isRu,
                onTap: () => ref.read(localeProvider.notifier)
                    .setLocale(const Locale('en')),
              ),
            ),
          ]),

          const SizedBox(height: 20),

          // Theme
          Text(s.theme,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _ChoiceChip(
                label: s.light,
                selected: !isDark,
                onTap: () {
                  if (isDark) ref.read(themeModeProvider.notifier).toggle();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChoiceChip(
                label: s.dark,
                selected: isDark,
                onTap: () {
                  if (!isDark) ref.read(themeModeProvider.notifier).toggle();
                },
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool   selected;
  final VoidCallback onTap;
  const _ChoiceChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade400,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : null,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}
