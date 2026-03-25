import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/l10n.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool  _obscure      = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final ok = await ref.read(authProvider.notifier)
        .login(_emailCtrl.text.trim(), _passwordCtrl.text);
    if (ok && mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final state  = ref.watch(authProvider);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Language toggle
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Consumer(builder: (ctx, ref, _) {
                    final locale = ref.watch(localeProvider);
                    final isRu   = locale.languageCode == 'ru';
                    return Row(children: [
                      GestureDetector(
                        onTap: () => ref.read(localeProvider.notifier).setLocale(const Locale('en')),
                        child: Text('EN', style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600,
                          color: !isRu ? AppColors.primary : Colors.grey)),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text('|', style: TextStyle(color: Colors.grey)),
                      ),
                      GestureDetector(
                        onTap: () => ref.read(localeProvider.notifier).setLocale(const Locale('ru')),
                        child: Text('RU', style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600,
                          color: isRu ? AppColors.primary : Colors.grey)),
                      ),
                    ]);
                  }),
                ],
              ),

              const SizedBox(height: 40),

              // Logo
              Center(
                child: Container(
                  width: 80, height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.message_rounded, color: Colors.white, size: 44),
                ),
              ),
              const SizedBox(height: 24),

              Text(S.of(context).isRu ? '\u0414\u043e\u0431\u0440\u043e \u043f\u043e\u0436\u0430\u043b\u043e\u0432\u0430\u0442\u044c' : 'Welcome back',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(S.of(context).isRu ? '\u0412\u043e\u0439\u0434\u0438\u0442\u0435 \u0432 \u0430\u043a\u043a\u0430\u0443\u043d\u0442' : 'Sign in to your account',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 40),

              // Error
              if (state.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.withOpacity(.4)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.error!, style: const TextStyle(color: Colors.red, fontSize: 13))),
                    GestureDetector(
                      onTap: () => ref.read(authProvider.notifier).clearError(),
                      child: const Icon(Icons.close, size: 16, color: Colors.red)),
                  ]),
                ),
                const SizedBox(height: 16),
              ],

              // Email
              _Field(
                controller: _emailCtrl,
                label:      S.of(context).email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),

              // Password
              _Field(
                controller:  _passwordCtrl,
                label:       S.of(context).password,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _login(),
                suffix: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              const SizedBox(height: 24),

              // Button
              ElevatedButton(
                onPressed: state.isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:         const EdgeInsets.symmetric(vertical: 16),
                  shape:           RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation:       0,
                ),
                child: state.isLoading
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(S.of(context).login, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 16),

              // Register link
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(S.of(context).noAccount + ' ', style: Theme.of(context).textTheme.bodySmall),
                GestureDetector(
                  onTap: () => context.go('/register'),
                  child: Text(S.of(context).register,
                    style: TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String  label;
  final bool    obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  const _Field({
    required this.controller,
    required this.label,
    this.obscureText     = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller:      controller,
      obscureText:     obscureText,
      keyboardType:    keyboardType,
      textInputAction: textInputAction,
      onSubmitted:     onSubmitted,
      style: TextStyle(
        color:    isDark ? AppColors.darkText : AppColors.lightText,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText:     label,
        suffixIcon:    suffix,
        filled:        true,
        fillColor:     isDark ? AppColors.darkSurface : AppColors.lightSurface,
        border:        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:   const BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
