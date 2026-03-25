import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/api_service.dart';
import '../../../core/models.dart';
import '../chats/widgets/user_avatar.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});
  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final _ctrl     = TextEditingController();
  List<UserModel> _results = [];
  bool            _loading = false;

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) { setState(() => _results = []); return; }
    setState(() => _loading = true);
    try {
      final data  = await ApiService().searchUsers(q.trim());
      final users = (data['users'] as List? ?? [])
          .map((u) => UserModel.fromJson(u)).toList();
      setState(() => _results = users);
    } catch (_) {
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s      = S.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.isRu ? '\u041a\u043e\u043d\u0442\u0430\u043a\u0442\u044b' : 'Contacts'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _ctrl,
              onChanged:  _search,
              decoration: InputDecoration(
                hintText:   s.searchHint,
                prefixIcon: const Icon(Icons.search),
                filled:     true,
                fillColor:  isDark ? AppColors.darkSurface : AppColors.lightSurface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:   BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _results.isEmpty && _ctrl.text.isNotEmpty
              ? Center(child: Text(s.noResults))
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (_, i) {
                    final user = _results[i];
                    return ListTile(
                      leading:  UserAvatar(user: user, name: user.displayName, size: 46),
                      title:    Text(user.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('@${user.username}'),
                      onTap: () async {
                        try {
                          final data   = await ApiService().createDirectChat(user.id);
                          final chatId = data['id'] as String;
                          if (context.mounted) context.push('/chat/$chatId');
                        } catch (_) {}
                      },
                    );
                  },
                ),
    );
  }
}
