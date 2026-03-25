import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiService {
  static const baseUrl = 'https://chat.trydev.tech/api';

  late final Dio _dio;
  final _storage = const FlutterSecureStorage();

  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl:        baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers:        {'Content-Type': 'application/json'},
    ));

    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'access_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          final refreshed = await _refreshToken();
          if (refreshed) {
            final token = await _storage.read(key: 'access_token');
            final opts   = error.requestOptions;
            opts.headers['Authorization'] = 'Bearer $token';
            final resp = await _dio.fetch(opts);
            handler.resolve(resp);
            return;
          }
        }
        handler.next(error);
      },
    ));
  }

  Future<bool> _refreshToken() async {
    try {
      final refresh = await _storage.read(key: 'refresh_token');
      if (refresh == null) return false;

      final resp = await Dio().post(
        '$baseUrl/auth/refresh',
        data: {'refreshToken': refresh},
      );
      if (resp.statusCode == 200 && resp.data['success'] == true) {
        final data = resp.data['data'];
        await _storage.write(key: 'access_token',  value: data['accessToken']);
        await _storage.write(key: 'refresh_token', value: data['refreshToken']);
        return true;
      }
    } catch (_) {}
    return false;
  }

  // -- Auth ---------------------------------------------
  Future<Map<String, dynamic>> login(String email, String password) async {
    final r = await _dio.post('/auth/login', data: {'email': email, 'password': password});
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> register(
      String email, String password, String username, String displayName) async {
    final r = await _dio.post('/auth/register', data: {
      'email': email, 'password': password,
      'username': username, 'displayName': displayName,
    });
    return r.data as Map<String, dynamic>;
  }

  Future<void> logout(String refreshToken) async {
    try { await _dio.post('/auth/logout', data: {'refreshToken': refreshToken}); } catch (_) {}
  }

  // -- Users ---------------------------------------------
  Future<Map<String, dynamic>> getMe() async {
    final r = await _dio.get('/users/me');
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> searchUsers(String query) async {
    final r = await _dio.get('/users/search', queryParameters: {'q': query});
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateProfile(String displayName, String? avatarUrl) async {
    final r = await _dio.put('/users/me', data: {'displayName': displayName, 'avatarUrl': avatarUrl});
    return r.data as Map<String, dynamic>;
  }

  // -- Chats ---------------------------------------------
  Future<Map<String, dynamic>> getChats() async {
    final r = await _dio.get('/chats');
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> createDirectChat(String targetUserId) async {
    final r = await _dio.post('/chats/direct', data: {'targetUserId': targetUserId});
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getMessages(String chatId, {int limit = 50, String? before}) async {
    final r = await _dio.get('/chats/$chatId/messages', queryParameters: {
      'limit': limit,
      if (before != null) 'before': before,
    });
    return r.data as Map<String, dynamic>;
  }

  Future<void> clearHistory(String chatId) async {
    await _dio.delete('/chats/$chatId/messages');
  }

  Future<void> deleteChat(String chatId) async {
    await _dio.delete('/chats/$chatId');
  }

  // -- Files ---------------------------------------------
  Future<String> uploadImage(String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final r = await _dio.post('/files/upload', data: form);
    return r.data['url'] as String;
  }

  Future<String> uploadFile(String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final r = await _dio.post('/files/upload', data: form);
    return r.data['url'] as String;
  }

  Future<String> uploadVoice(String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: 'voice.m4a'),
    });
    final r = await _dio.post('/files/upload-voice', data: form);
    return r.data['url'] as String;
  }

  // -- App state
  Future<void> setBackground(bool isBackground) async {
    try {
      await _dio.post('/push/background', data: {'isBackground': isBackground});
    } catch (_) {}
  }

  // -- Push notifications
  Future<void> registerPushToken(String token) async {
    try { await _dio.post('/push/token', data: {'token': token}); } catch (_) {}
  }

  // -- Token helpers -------------------------------------
  Future<void> saveTokens(String access, String refresh) async {
    await _storage.write(key: 'access_token',  value: access);
    await _storage.write(key: 'refresh_token', value: refresh);
  }

  Future<String?> getAccessToken() => _storage.read(key: 'access_token');
  Future<String?> getRefreshToken() => _storage.read(key: 'refresh_token');

  Future<void> clearTokens() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
  }
}
