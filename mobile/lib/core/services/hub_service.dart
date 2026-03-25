import 'package:signalr_netcore/signalr_client.dart';
import 'api_service.dart';

typedef MessageHandler = void Function(Map<String, dynamic> msg);
typedef StatusHandler  = void Function(String userId, bool isOnline);
typedef TypingHandler  = void Function(String userId, String chatId);

class HubService {
  static final HubService _instance = HubService._internal();
  factory HubService() => _instance;
  HubService._internal();

  HubConnection? _connection;

  final List<MessageHandler> _messageHandlers = [];
  final List<StatusHandler>  _statusHandlers  = [];
  final List<TypingHandler>  _typingHandlers  = [];

  bool get isConnected =>
      _connection?.state == HubConnectionState.Connected;

  Future<void> connect() async {
    final token = await ApiService().getAccessToken();
    if (token == null) return;

    await disconnect();

    final url = 'https://chat.trydev.tech/hubs/chat?access_token=${Uri.encodeComponent(token)}';

    _connection = HubConnectionBuilder()
        .withUrl(url)
        .withAutomaticReconnect(retryDelays: [0, 2000, 5000, 10000, 30000])
        .build();

    _connection!.on('ReceiveMessage', (args) {
      if (args == null || args.isEmpty) return;
      final msg = Map<String, dynamic>.from(args[0] as Map);
      for (final h in List.from(_messageHandlers)) h(msg);
    });

    _connection!.on('UserOnline', (args) {
      if (args == null || args.isEmpty) return;
      final userId = args[0].toString();
      for (final h in List.from(_statusHandlers)) h(userId, true);
    });

    _connection!.on('UserOffline', (args) {
      if (args == null || args.isEmpty) return;
      final userId = args[0].toString();
      for (final h in List.from(_statusHandlers)) h(userId, false);
    });

    _connection!.on('TypingStarted', (args) {
      if (args == null || args.length < 2) return;
      for (final h in List.from(_typingHandlers))
        h(args[0].toString(), args[1].toString());
    });

    await _connection!.start();
  }

  Future<void> disconnect() async {
    await _connection?.stop();
    _connection = null;
  }

  Future<void> reconnect() async {
    try {
      if (_connection == null) return;
      await _connection!.start();
    } catch (_) {}
  }

  Future<void> joinChat(String chatId) async {
    if (!isConnected) return;
    await _connection!.invoke('JoinChat', args: [chatId]);
  }

  Future<void> sendMessage(String chatId, String content) async {
    if (!isConnected) return;
    await _connection!.invoke('SendMessage', args: [{'chatId': chatId, 'content': content}]);
  }

  Future<void> startTyping(String chatId) async {
    if (!isConnected) return;
    await _connection!.invoke('StartTyping', args: [chatId]);
  }

  Future<void> stopTyping(String chatId) async {
    if (!isConnected) return;
    await _connection!.invoke('StopTyping', args: [chatId]);
  }

  void onMessage(MessageHandler h)  => _messageHandlers.add(h);
  void onStatus(StatusHandler h)    => _statusHandlers.add(h);
  void onTyping(TypingHandler h)     => _typingHandlers.add(h);

  void clearHandlers() {
    _messageHandlers.clear();
    _statusHandlers.clear();
    _typingHandlers.clear();
  }
}
