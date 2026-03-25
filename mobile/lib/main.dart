import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/app_theme.dart';
import 'core/router.dart';
import 'core/l10n.dart';
import 'core/services/update_service.dart';
import 'core/services/push_service.dart';
import 'core/services/api_service.dart';
import 'features/providers.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  await Firebase.initializeApp();
  await PushService().init();
  runApp(const ProviderScope(child: MessengerApp()));
}

class MessengerApp extends ConsumerStatefulWidget {
  const MessengerApp({super.key});
  @override
  ConsumerState<MessengerApp> createState() => _MessengerAppState();
}

class _MessengerAppState extends ConsumerState<MessengerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final loggedIn = ref.read(authProvider).user != null;
    if (!loggedIn) return;
    if (state == AppLifecycleState.paused) {
      ApiService().setBackground(true);
    } else if (state == AppLifecycleState.resumed) {
      ApiService().setBackground(false);
    }
  }

  Future<void> _checkUpdate() async {
    await Future.delayed(const Duration(seconds: 3));
    try {
      final update = await UpdateService().checkForUpdate();
      if (update == null) return;
      final ctx = navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        await UpdateService().showUpdateDialog(ctx, update);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark  = ref.watch(themeModeProvider);
    final router  = ref.watch(routerProvider);
    final locale  = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'Messenger',
      debugShowCheckedModeBanner: false,
      theme:        AppTheme.light(),
      darkTheme:    AppTheme.dark(),
      themeMode:    isDark ? ThemeMode.dark : ThemeMode.light,
      locale:       locale,
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: [
        SDelegate(locale),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
