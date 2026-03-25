import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers.dart';
import '../../../core/theme/app_theme.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _emailCtrl    = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _nameCtrl     = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl  = TextEditingController();
  bool  _obscure      = true;

  @override
  void dispose() {
    _emailCtrl.dispose(); _usernameCtrl.dispose();
    _nameCtrl.dispose();  _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_emailCtrl.text.trim().isEmpty)    return 'Enter email';
    if (!_emailCtrl.text.contains('@'))    return 'Invalid email';
    if (_usernameCtrl.text.trim().length < 5) return 'Username min 5 chars';
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(_usernameCtrl.text.trim()))
      return 'Username: lowercase letters, digits, underscore only';
    if (_nameCtrl.text.trim().length < 2)  return 'Display name min 2 chars';
    if (_passwordCtrl.text.length < 8)     return 'Password min 8 chars';
    if (_passwordCtrl.text != _confirmCtrl.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _register() async {
    final err = _validate();
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final ok = await ref.read(authProvider.notifier).register(
      _emailCtrl.text.trim(), _passwordCtrl.text,
      _usernameCtrl.text.trim().toLowerCase(), _nameCtrl.text.trim(),
    );
    if (ok && mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Center(
                child: Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(Icons.message_rounded, color: Colors.white, size: 38),
                ),
              ),
              const SizedBox(height: 20),
              Text('Create account', textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Join Messenger today', textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 32),

              if (state.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.withOpacity(.4)),
                  ),
                  child: Text(state.error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
                ),
                const SizedBox(height: 12),
              ],

              _buildField(_emailCtrl, 'Email', keyboardType: TextInputType.emailAddress),
              const SizedBox(height: 10),
              _buildField(_usernameCtrl, 'Username (@handle)',
                hint: '5-32 chars: lowercase, digits, underscore'),
              const SizedBox(height: 10),
              _buildField(_nameCtrl, 'Display name'),
              const SizedBox(height: 10),
              _buildField(_passwordCtrl, 'Password', obscure: _obscure,
                suffix: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _obscure = !_obscure),
                )),
              const SizedBox(height: 10),
              _buildField(_confirmCtrl, 'Confirm password', obscure: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _register()),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: state.isLoading ? null : _register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: state.isLoading
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Create Account',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 16),

              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Already have an account? ', style: Theme.of(context).textTheme.bodySmall),
                GestureDetector(
                  onTap: () => context.go('/login'),
                  child: const Text('Sign In',
                    style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, {
    bool obscure = false, TextInputType? keyboardType,
    String? hint, Widget? suffix, TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      style: TextStyle(color: isDark ? AppColors.darkText : AppColors.lightText, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(fontSize: 12, color: isDark ? AppColors.darkTextSec : AppColors.lightTextSec),
        suffixIcon: suffix,
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        border:        OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
