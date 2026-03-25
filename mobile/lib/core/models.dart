class UserModel {
  final String  id;
  final String  email;
  final String  username;
  final String  displayName;
  final String? avatarUrl;
  final bool    isOnline;
  final String  createdAt;
  final String? lastSeenAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.isOnline  = false,
    required this.createdAt,
    this.lastSeenAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
    id:          j['id'],
    email:       j['email'] ?? '',
    username:    j['username'],
    displayName: j['displayName'],
    avatarUrl:   j['avatarUrl'],
    isOnline:    j['isOnline'] ?? false,
    createdAt:   j['createdAt'] ?? '',
    lastSeenAt:  j['lastSeenAt'],
  );

  UserModel copyWith({bool? isOnline, String? avatarUrl, String? displayName}) => UserModel(
    id: id, email: email, username: username,
    displayName: displayName ?? this.displayName,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    isOnline: isOnline ?? this.isOnline,
    createdAt: createdAt, lastSeenAt: lastSeenAt,
  );
}

class MessageModel {
  final String  id;
  final String  chatId;
  final String  senderId;
  final String  senderUsername;
  final String  content;
  final String  sentAt;
  final bool    isEdited;
  final bool    isRead;

  const MessageModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderUsername,
    required this.content,
    required this.sentAt,
    this.isEdited = false,
    this.isRead   = false,
  });

  factory MessageModel.fromJson(Map<String, dynamic> j) => MessageModel(
    id:              j['id'],
    chatId:          j['chatId'],
    senderId:        j['senderId'],
    senderUsername:  j['senderUsername'],
    content:         j['content'],
    sentAt:          j['sentAt'],
    isEdited:        j['isEdited'] ?? false,
    isRead:          j['isRead'] ?? false,
  );

  bool get isImage => content.contains('![image](');

  String? get imageUrl {
    final r = RegExp(r'!\[image\]\((https?://[^)]+)\)');
    return r.firstMatch(content)?.group(1);
  }

  String? get voiceUrl {
    final r = RegExp(r'!\[voice\]\((https?://[^)]+)\)');
    return r.firstMatch(content)?.group(1);
  }

  Map<String, String>? get fileInfo {
    final r = RegExp(r'!\[file\]\((https?://[^|]+)\|([^)]+)\)');
    final m = r.firstMatch(content);
    if (m == null) return null;
    return {'url': m.group(1)!, 'name': m.group(2)!};
  }

  String get textContent => content
      .replaceAll(RegExp(r'!\[image\]\([^)]+\)'), '')
      .replaceAll(RegExp(r'!\[voice\]\([^)]+\)'), '')
      .replaceAll(RegExp(r'!\[file\]\([^)]+\)'), '')
      .trim();
}

class ChatModel {
  final String         id;
  final String         type;
  final String?        name;
  final List<UserModel> members;
  final MessageModel?  lastMessage;
  final int            unreadCount;

  const ChatModel({
    required this.id,
    required this.type,
    this.name,
    required this.members,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory ChatModel.fromJson(Map<String, dynamic> j) => ChatModel(
    id:          j['id'],
    type:        j['type'],
    name:        j['name'],
    members:     (j['members'] as List? ?? [])
                   .map((m) => UserModel.fromJson(m as Map<String, dynamic>))
                   .toList(),
    lastMessage: j['lastMessage'] != null
                   ? MessageModel.fromJson(j['lastMessage'])
                   : null,
    unreadCount: j['unreadCount'] ?? 0,
  );

  String chatName(String myId) {
    if (type == 'Direct') {
      final other = members.firstWhere(
        (m) => m.id != myId,
        orElse: () => members.first,
      );
      return other.displayName;
    }
    return name ?? 'Group';
  }

  UserModel? otherMember(String myId) {
    if (type != 'Direct') return null;
    try {
      return members.firstWhere((m) => m.id != myId);
    } catch (_) {
      return null;
    }
  }

  ChatModel copyWithMembers(List<UserModel> m) => ChatModel(
    id: id, type: type, name: name, members: m,
    lastMessage: lastMessage, unreadCount: unreadCount,
  );
}
