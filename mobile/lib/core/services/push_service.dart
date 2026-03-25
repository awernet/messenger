import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_service.dart';

@pragma('vm:entry-point')
Future<void> _bgHandler(RemoteMessage message) async {
  await PushService.showNotification(message);
}

class PushService {
  static final PushService _instance = PushService._internal();
  factory PushService() => _instance;
  PushService._internal();

  static final _local = FlutterLocalNotificationsPlugin();
  static const _channelId   = 'messenger_messages';
  static const _channelName = 'Messages';

  Future<void> init() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios     = DarwinInitializationSettings();
      await _local.initialize(const InitializationSettings(android: android, iOS: ios));

      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel(
            _channelId, _channelName,
            description: 'Messenger incoming messages',
            importance:  Importance.high,
            playSound:   true,
          ));

      await FirebaseMessaging.instance.requestPermission(
        alert: true, badge: true, sound: true,
      );

      FirebaseMessaging.onBackgroundMessage(_bgHandler);
      FirebaseMessaging.onMessage.listen((msg) => showNotification(msg));
      FirebaseMessaging.instance.onTokenRefresh.listen((t) => registerTokenAfterLogin());
    } catch (e) {
      debugPrint('PushService init error: $e');
    }
  }

  // Call this after user logs in (token is available in ApiService)
  Future<void> registerTokenAfterLogin() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint('FCM registering token after login: ${token?.substring(0, 20)}...');
      if (token != null) {
        await ApiService().registerPushToken(token);
        debugPrint('FCM token registered on server OK');
      }
    } catch (e) {
      debugPrint('FCM registerToken error: $e');
    }
  }

  static Future<void> showNotification(RemoteMessage message) async {
    final title  = message.notification?.title ?? message.data['title'] ?? 'Messenger';
    final body   = message.notification?.body  ?? message.data['body']  ?? '';
    final chatId = message.data['chatId'] ?? '';
    // Use stable id based on chatId so notifications replace each other
    final notifId = chatId.isNotEmpty ? chatId.hashCode.abs() % 100000 : message.hashCode;
    await _local.show(
      notifId, title, body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId, _channelName,
          importance: Importance.high,
          priority:   Priority.high,
          playSound:  true,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
      ),
    );
  }
}
