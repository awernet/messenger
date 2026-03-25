import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>((ref) {
  return LocaleNotifier();
});

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier() : super(const Locale('en')) { _load(); }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code  = prefs.getString('locale') ?? 'en';
    state = Locale(code);
  }

  Future<void> setLocale(Locale locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', locale.languageCode);
  }
}

class S {
  final Locale locale;
  S(this.locale);

  static S of(BuildContext context) {
    return Localizations.of<S>(context, S) ?? S(const Locale('en'));
  }

  bool get isRu => locale.languageCode == 'ru';

  String t(String en, String ru) => isRu ? ru : en;

  // Auth
  String get login        => t('Sign In', '\u0412\u043e\u0439\u0442\u0438');
  String get register     => t('Sign Up', '\u0420\u0435\u0433\u0438\u0441\u0442\u0440\u0430\u0446\u0438\u044f');
  String get email        => t('Email', '\u042d\u043b. \u043f\u043e\u0447\u0442\u0430');
  String get password     => t('Password', '\u041f\u0430\u0440\u043e\u043b\u044c');
  String get username     => t('Username', '\u0418\u043c\u044f \u043f\u043e\u043b\u044c\u0437\u043e\u0432\u0430\u0442\u0435\u043b\u044f');
  String get noAccount    => t('No account?', '\u041d\u0435\u0442 \u0430\u043a\u043a\u0430\u0443\u043d\u0442\u0430?');
  String get haveAccount  => t('Have account?', '\u0423\u0436\u0435 \u0435\u0441\u0442\u044c \u0430\u043a\u043a\u0430\u0443\u043d\u0442?');

  // Main
  String get messenger    => t('Messenger', '\u041c\u0435\u0441\u0441\u0435\u043d\u0434\u0436\u0435\u0440');
  String get myProfile    => t('My Profile', '\u041c\u043e\u0439 \u043f\u0440\u043e\u0444\u0438\u043b\u044c');
  String get settings     => t('Settings', '\u041d\u0430\u0441\u0442\u0440\u043e\u0439\u043a\u0438');
  String get language     => t('Language', '\u042f\u0437\u044b\u043a \u0438\u043d\u0442\u0435\u0440\u0444\u0435\u0439\u0441\u0430');
  String get theme        => t('Theme', '\u0422\u0435\u043c\u0430');
  String get light        => t('Light', '\u0421\u0432\u0435\u0442\u043b\u0430\u044f');
  String get dark         => t('Dark', '\u0422\u0451\u043c\u043d\u0430\u044f');
  String get russian      => t('Russian', '\u0420\u0443\u0441\u0441\u043a\u0438\u0439');
  String get english      => t('English', '\u0410\u043d\u0433\u043b\u0438\u0439\u0441\u043a\u0438\u0439');
  String get logout       => t('Log out', '\u0412\u044b\u0439\u0442\u0438');
  String get profile      => t('Profile', '\u041f\u0440\u043e\u0444\u0438\u043b\u044c');
  String get save         => t('Save', '\u0421\u043e\u0445\u0440\u0430\u043d\u0438\u0442\u044c');
  String get cancel       => t('Cancel', '\u041e\u0442\u043c\u0435\u043d\u0430');

  // Chats
  String get newChat      => t('New chat', '\u041d\u043e\u0432\u044b\u0439 \u0447\u0430\u0442');
  String get noChats      => t('No chats yet', '\u041d\u0435\u0442 \u0447\u0430\u0442\u043e\u0432');
  String get startChat    => t('Start a new conversation', '\u041d\u0430\u0447\u043d\u0438\u0442\u0435 \u043d\u043e\u0432\u044b\u0439 \u0447\u0430\u0442');
  String get searchHint   => t('Search by name or @username', '\u041f\u043e\u0438\u0441\u043a \u043f\u043e \u0438\u043c\u0435\u043d\u0438 \u0438\u043b\u0438 @\u043d\u0438\u043a');
  String get noResults    => t('No users found', '\u041d\u0438\u043a\u0442\u043e \u043d\u0435 \u043d\u0430\u0439\u0434\u0435\u043d');

  // Chat
  String get typeMessage  => t('Message...', '\u0421\u043e\u043e\u0431\u0449\u0435\u043d\u0438\u0435...');
  String get noMessages   => t('No messages yet', '\u041d\u0435\u0442 \u0441\u043e\u043e\u0431\u0449\u0435\u043d\u0438\u0439');
  String get online       => t('Online', '\u0412 \u0441\u0435\u0442\u0438');
  String get lastSeen     => t('Last seen ', '\u0411\u044b\u043b(\u0430) ');
  String get clearHistory => t('Clear history', '\u041e\u0447\u0438\u0441\u0442\u0438\u0442\u044c \u0438\u0441\u0442\u043e\u0440\u0438\u044e');
  String get deleteChat   => t('Delete chat', '\u0423\u0434\u0430\u043b\u0438\u0442\u044c \u0447\u0430\u0442');
  String get voice        => t('Voice', '\u0413\u043e\u043b\u043e\u0441\u043e\u0432\u043e\u0435');
  String get file         => t('File', '\u0424\u0430\u0439\u043b');
  String get photo        => t('Photo', '\u0424\u043e\u0442\u043e');
  String get sending      => t('Sending...', '\u041e\u0442\u043f\u0440\u0430\u0432\u043a\u0430...');
}

class SDelegate extends LocalizationsDelegate<S> {
  final Locale locale;
  const SDelegate(this.locale);
  @override bool isSupported(Locale l) => ['en', 'ru'].contains(l.languageCode);
  @override Future<S> load(Locale l) async => S(locale);
  @override bool shouldReload(SDelegate old) => old.locale != locale;
}
