import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/api_service.dart';
import '../../providers.dart';
import '../../chats/widgets/user_avatar.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late TextEditingController _nameCtrl;
  bool   _saving    = false;
  bool   _saved     = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    _nameCtrl = TextEditingController(text: user?.displayName ?? '');
  }

  @override
  void dispose() { _nameCtrl.dispose(); super.dispose(); }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final file   = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null || !mounted) return;

    setState(() { _saving = true; _error = null; });
    try {
      final url  = await ApiService().uploadImage(file.path);
      final data = await ApiService().updateProfile(_nameCtrl.text.trim(), url);
      if (data['success'] == true) {
        final user = ref.read(authProvider).user;
        if (user != null) {
          ref.read(authProvider.notifier)
              .updateUser(user.copyWith(avatarUrl: url));
        }
        _showSaved();
      }
    } catch (_) {
      setState(() => _error = 'Upload failed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().length < 2) {
      setState(() => _error = 'Name too short');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final user = ref.read(authProvider).user;
      final data = await ApiService().updateProfile(
        _nameCtrl.text.trim(), user?.avatarUrl);
      if (data['success'] == true && data['data'] != null) {
        _showSaved();
      }
    } catch (_) {
      setState(() => _error = 'Save failed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSaved() {
    setState(() => _saved = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _saved = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final user   = ref.watch(authProvider).user;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_saved ? 'Saved!' : 'Save',
                    style: TextStyle(
                      color:      _saved ? AppColors.online : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    )),
          ),
        ],
      ),

      body: SingleChildScrollView(
        child: Column(children: [
          // Avatar section
          Container(
            color:   isDark ? AppColors.darkSurface : AppColors.lightSurface,
            padding: const EdgeInsets.symmetric(vertical: 32),
            child:   Center(
              child: Stack(
                children: [
                  UserAvatar(user: user, name: user?.displayName ?? '?', size: 90),
                  Positioned(
                    bottom: 0, right: 0,
                    child: GestureDetector(
                      onTap: _pickAvatar,
                      child: Container(
                        width: 28, height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.primary, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Fields
          _Section(children: [
            _InfoField(
              label:      'Display name',
              controller: _nameCtrl,
              editable:   true,
            ),
            const Divider(height: 1, indent: 16),
            _InfoField(
              label: 'Username',
              value: '@${user?.username ?? ''}',
            ),
            const Divider(height: 1, indent: 16),
            _InfoField(
              label: 'Email',
              value: user?.email ?? '',
            ),
          ]),

          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ),

          const SizedBox(height: 24),

          // App version
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) {
              final ver = snap.data?.version ?? '...';
              return Center(
                child: Text('Version $ver',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white38 : Colors.black38)),
              );
            },
          ),

          const SizedBox(height: 24),

          // Logout
          _Section(children: [
            ListTile(
              leading:   const Icon(Icons.logout, color: Colors.red),
              title:     const Text('Log out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                await ref.read(authProvider.notifier).logout();
              },
            ),
          ]),
        ]),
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
      margin:     const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color:        isDark ? AppColors.darkSurface : AppColors.lightBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? AppColors.darkDivider : AppColors.lightDivider),
      ),
      child: Column(children: children),
    );
  }
}

class _InfoField extends StatelessWidget {
  final String  label;
  final String? value;
  final TextEditingController? controller;
  final bool    editable;

  const _InfoField({required this.label, this.value, this.controller, this.editable = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;

    if (editable && controller != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextField(
          controller: controller,
          style:      TextStyle(color: textColor, fontSize: 15),
          decoration: InputDecoration(
            labelText:      label,
            labelStyle:     TextStyle(color: isDark ? AppColors.darkTextSec : AppColors.lightTextSec),
            border:         InputBorder.none,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        Text(label,
          style: TextStyle(fontSize: 13, color: isDark ? AppColors.darkTextSec : AppColors.lightTextSec)),
        const Spacer(),
        Text(value ?? '',
          style: TextStyle(fontSize: 15, color: textColor)),
      ]),
    );
  }
}
