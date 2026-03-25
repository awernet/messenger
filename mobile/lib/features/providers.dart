import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/models.dart';
import '../core/services/api_service.dart';
import '../core/services/hub_service.dart';
import '../core/services/push_service.dart';

// -- Theme ---------------------------------------------
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, bool>((ref) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<bool> {
  ThemeModeNotifier() : super(true) { _load(); }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    state = p.getBool('dark_mode') ?? true;
  }

  Future<void> toggle() async {
    state = !state;
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark_mode', state);
  }
}

// -- Auth ----------------------------------------------
class AuthState {
  final UserModel? user;
  final bool       isLoading;
  final String?    error;
  const AuthState({this.user, this.isLoading = false, this.error});
  AuthState copyWith({UserModel? user, bool? isLoading, String? error}) =>
      AuthState(user: user ?? this.user, isLoading: isLoading ?? this.isLoading, error: error);
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;
  AuthNotifier(this._ref) : super(const AuthState()) { _tryRestore(); }

  Future<void> _tryRestore() async {
    try {
      final token = await ApiService().getAccessToken();
      if (token == null) return;
      try {
        final data = await ApiService().getMe();
        if (data['success'] == true) {
          final user = UserModel.fromJson(data['data']);
          state = AuthState(user: user);
          await _connectHub();
        }
      } catch (_) {
        await ApiService().clearTokens();
      }
    } catch (_) {
      // BAD_DECRYPT or other storage error - clear and show login
      try { await ApiService().clearTokens(); } catch (_) {}
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final data = await ApiService().login(email, password);
      if (data['success'] == true) {
        final d = data['data'];
        await ApiService().saveTokens(d['accessToken'], d['refreshToken']);
        final user = UserModel.fromJson(d['user']);
        state = AuthState(user: user);
        await _connectHub();
        // Register FCM push token after login
        PushService().registerTokenAfterLogin();
        return true;
      }
      state = state.copyWith(isLoading: false, error: data['error'] ?? 'Login failed');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Network error');
      return false;
    }
  }

  Future<bool> register(String email, String password, String username, String displayName) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final data = await ApiService().register(email, password, username, displayName);
      if (data['success'] == true) {
        final d = data['data'];
        await ApiService().saveTokens(d['accessToken'], d['refreshToken']);
        final user = UserModel.fromJson(d['user']);
        state = AuthState(user: user);
        await _connectHub();
        // Register FCM push token after login
        PushService().registerTokenAfterLogin();
        return true;
      }
      state = state.copyWith(isLoading: false, error: data['error'] ?? 'Registration failed');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Network error');
      return false;
    }
  }

  Future<void> logout() async {
    final refresh = await ApiService().getRefreshToken();
    if (refresh != null) await ApiService().logout(refresh);
    await ApiService().clearTokens();
    await HubService().disconnect();
    _ref.read(chatsProvider.notifier).clear();
    state = const AuthState();
  }

  Future<void> _connectHub() async {
    final hub = HubService();
    hub.clearHandlers();
    await hub.connect();
    final chatsNotifier = _ref.read(chatsProvider.notifier);
    hub.onMessage((msg) => chatsNotifier.receiveMessage(msg));
    hub.onStatus((userId, isOnline) => chatsNotifier.updateMemberOnline(userId, isOnline));
  }

  void clearError() => state = state.copyWith(error: null);

  void updateUser(UserModel user) => state = state.copyWith(user: user);
}

// -- Chats ---------------------------------------------
class ChatsState {
  final List<ChatModel>               chats;
  final Map<String, List<MessageModel>> messages;
  final String?                       activeChatId;
  final bool                          isLoading;
  final Map<String, List<String>>     typingUsers;
  const ChatsState({
    this.chats = const [], this.messages = const {},
    this.activeChatId, this.isLoading = false, this.typingUsers = const {},
  });
  ChatsState copyWith({
    List<ChatModel>? chats, Map<String, List<MessageModel>>? messages,
    String? activeChatId, bool? isLoading, Map<String, List<String>>? typingUsers,
    bool clearActive = false,
  }) => ChatsState(
    chats:        chats ?? this.chats,
    messages:     messages ?? this.messages,
    activeChatId: clearActive ? null : (activeChatId ?? this.activeChatId),
    isLoading:    isLoading ?? this.isLoading,
    typingUsers:  typingUsers ?? this.typingUsers,
  );
}

final chatsProvider = StateNotifierProvider<ChatsNotifier, ChatsState>((ref) {
  return ChatsNotifier();
});

class ChatsNotifier extends StateNotifier<ChatsState> {
  ChatsNotifier() : super(const ChatsState());

  Future<void> loadChats() async {
    state = state.copyWith(isLoading: true);
    try {
      final data = await ApiService().getChats();
      if (data['success'] == true) {
        final chats = (data['data'] as List)
            .map((c) => ChatModel.fromJson(c as Map<String, dynamic>))
            .toList();
        state = state.copyWith(chats: chats, isLoading: false);
      }
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> loadMessages(String chatId, {String? before}) async {
    try {
      final data = await ApiService().getMessages(chatId, before: before);
      if (data['success'] == true) {
        final msgs = (data['data'] as List)
            .map((m) => MessageModel.fromJson(m as Map<String, dynamic>))
            .toList()
          ..sort((a, b) => a.sentAt.compareTo(b.sentAt));

        final current = Map<String, List<MessageModel>>.from(state.messages);
        if (before != null) {
          current[chatId] = [...msgs, ...(current[chatId] ?? [])];
        } else {
          current[chatId] = msgs;
        }
        state = state.copyWith(messages: current);
      }
    } catch (_) {}
  }

  void receiveMessage(Map<String, dynamic> json) {
    final msg    = MessageModel.fromJson(json);
    final current = Map<String, List<MessageModel>>.from(state.messages);
    current[msg.chatId] = [...(current[msg.chatId] ?? []), msg];
    state = state.copyWith(messages: current);

    // Update last message in chat list
    final chats = state.chats.map((c) {
      if (c.id != msg.chatId) return c;
      return ChatModel(
        id: c.id, type: c.type, name: c.name, members: c.members,
        lastMessage: msg, unreadCount: c.id == state.activeChatId ? 0 : c.unreadCount + 1,
      );
    }).toList();
    state = state.copyWith(chats: chats);
  }

  void updateMemberOnline(String userId, bool isOnline) {
    final chats = state.chats.map((c) => c.copyWithMembers(
      c.members.map((m) => m.id == userId ? m.copyWith(isOnline: isOnline) : m).toList(),
    )).toList();
    state = state.copyWith(chats: chats);
  }

  Future<ChatModel?> createDirect(String targetUserId) async {
    try {
      final data = await ApiService().createDirectChat(targetUserId);
      if (data['success'] == true) {
        final chat = ChatModel.fromJson(data['data']);
        final exists = state.chats.any((c) => c.id == chat.id);
        if (!exists) {
          state = state.copyWith(chats: [chat, ...state.chats]);
        }
        return chat;
      }
    } catch (_) {}
    return null;
  }

  void setActiveChat(String? id) => state = state.copyWith(activeChatId: id, clearActive: id == null);

  Future<void> clearHistory(String chatId) async {
    await ApiService().clearHistory(chatId);
    final msgs = Map<String, List<MessageModel>>.from(state.messages);
    msgs[chatId] = [];
    state = state.copyWith(messages: msgs);
  }

  Future<void> deleteChat(String chatId) async {
    await ApiService().deleteChat(chatId);
    state = state.copyWith(
      chats:   state.chats.where((c) => c.id != chatId).toList(),
      clearActive: state.activeChatId == chatId,
    );
  }

  void clear() => state = const ChatsState();
}
