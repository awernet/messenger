import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/api_service.dart';
import '../../../core/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers.dart';
import 'user_avatar.dart';

class SearchUserSheet extends ConsumerStatefulWidget {
  const SearchUserSheet({super.key});
  @override
  ConsumerState<SearchUserSheet> createState() => _SearchUserSheetState();
}

class _SearchUserSheetState extends ConsumerState<SearchUserSheet> {
  final _ctrl      = TextEditingController();
  List<UserModel>  _results  = [];
  bool             _loading  = false;
  String           _error    = '';

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  Future<void> _search(String q) async {
    if (q.trim().length < 2) { setState(() => _results = []); return; }
    setState(() { _loading = true; _error = ''; });
    try {
      final data = await ApiService().searchUsers(q.trim());
      if (data['success'] == true) {
        setState(() {
          _results = (data['data']['items'] as List)
              .map((u) => UserModel.fromJson(u as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (_) {
      setState(() => _error = 'Search failed');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _startChat(UserModel user) async {
    Navigator.pop(context);
    final chat = await ref.read(chatsProvider.notifier).createDirect(user.id);
    if (chat != null && mounted) {
      context.push('/chat/${chat.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppColors.darkSurface : AppColors.lightBg;

    return Container(
      height:      MediaQuery.of(context).size.height * 0.85,
      decoration:  BoxDecoration(
        color:        bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(children: [
        const SizedBox(height: 8),
        Container(
          width: 36, height: 4,
          decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller:   _ctrl,
            autofocus:    true,
            onChanged:    _search,
            decoration: InputDecoration(
              hintText:  'Search by name or @username',
              prefixIcon: const Icon(Icons.search),
              filled:     true,
              fillColor:  isDark ? AppColors.darkBg : AppColors.lightSurface,
              border:     OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:   BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),

        Expanded(child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error.isNotEmpty
                ? Center(child: Text(_error, style: const TextStyle(color: Colors.red)))
                : _results.isEmpty && _ctrl.text.length >= 2
                    ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.person_search, size: 48, color: AppColors.offline),
                        const SizedBox(height: 12),
                        Text('No users found', style: Theme.of(context).textTheme.bodySmall),
                      ]))
                    : ListView.builder(
                        itemCount:   _results.length,
                        itemBuilder: (_, i) {
                          final u = _results[i];
                          return ListTile(
                            leading: UserAvatar(user: u, name: u.displayName, size: 46),
                            title:   Text(u.displayName,
                              style: TextStyle(fontWeight: FontWeight.w500,
                                color: isDark ? AppColors.darkText : AppColors.lightText)),
                            subtitle: Text('@${u.username}',
                              style: TextStyle(color: AppColors.offline, fontSize: 13)),
                            trailing: u.isOnline
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.online.withOpacity(.15),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text('online',
                                      style: TextStyle(color: AppColors.online, fontSize: 12)))
                                : null,
                            onTap: () => _startChat(u),
                          );
                        },
                      )),
      ]),
    );
  }
}
