import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_sound/flutter_sound.dart';

import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'package:path/path.dart' as p;
import '../../../core/l10n.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../../providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models.dart';
import '../../../core/services/hub_service.dart';
import '../../../core/services/api_service.dart';
import '../widgets/user_avatar.dart';
import 'package:timeago/timeago.dart' as timeago;

class ChatScreen extends ConsumerStatefulWidget {
  final String chatId;
  const ChatScreen({super.key, required this.chatId});
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textCtrl  = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool  _showEmoji = false;
  bool  _sending   = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(chatsProvider.notifier).loadMessages(widget.chatId);
      HubService().joinChat(widget.chatId);
    });
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        if (animate) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        } else {
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        }
      }
    });
  }

  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    _textCtrl.clear();
    setState(() => _showEmoji = false);
    await HubService().sendMessage(widget.chatId, text);
    _scrollToBottom();
  }

  Future<void> _sendMedia(String url, String type) async {
    String msg;
    if (type == 'voice') {
      msg = '![voice]($url)';
    } else if (type.startsWith('file:')) {
      final name = type.substring(5);
      msg = '![file]($url|$name)';
    } else {
      msg = '![image]($url)';
    }
    await HubService().sendMessage(widget.chatId, msg);
    _scrollToBottom();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final files  = await picker.pickMultiImage(imageQuality: 85);
    if (files.isEmpty || !mounted) return;

    setState(() => _sending = true);
    try {
      for (final file in files) {
        final url = await ApiService().uploadImage(file.path);
        await HubService().sendMessage(widget.chatId, '![image]($url)');
        _scrollToBottom();
      }
      _textCtrl.clear();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to send image')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showChatMenu() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context:         context,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        Container(width: 36, height: 4,
          decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2))),
        ListTile(
          leading: const Icon(Icons.refresh),
          title: Text(S.of(context).clearHistory),
          onTap: () async {
            Navigator.pop(context);
            await ref.read(chatsProvider.notifier).clearHistory(widget.chatId);
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_outline, color: Colors.red),
          title: Text(S.of(context).deleteChat, style: const TextStyle(color: Colors.red)),
          onTap: () async {
            Navigator.pop(context);
            await ref.read(chatsProvider.notifier).deleteChat(widget.chatId);
            if (mounted) context.go('/');
          },
        ),
        const SizedBox(height: 16),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatsState = ref.watch(chatsProvider);
    final authState  = ref.watch(authProvider);
    final myId       = authState.user?.id ?? '';
    final chat       = chatsState.chats.firstWhere((c) => c.id == widget.chatId,
        orElse: () => ChatModel(id: widget.chatId, type: 'Direct', members: []));
    final msgs       = chatsState.messages[widget.chatId] ?? [];
    final other      = chat.otherMember(myId);
    final isDark     = Theme.of(context).brightness == Brightness.dark;

    // Auto scroll on new message
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(animate: false));

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        title: Row(children: [
          UserAvatar(user: other, name: chat.chatName(myId), size: 36),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(chat.chatName(myId),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                maxLines: 1, overflow: TextOverflow.ellipsis),
              if (other != null)
                Text(
                  other.isOnline ? 'Online' : _lastSeen(other.lastSeenAt),
                  style: TextStyle(
                    fontSize: 12,
                    color:    other.isOnline ? AppColors.online : AppColors.offline,
                  ),
                ),
            ],
          )),
        ]),
        titleSpacing: 0,
        actions: [
          IconButton(icon: const Icon(Icons.more_vert), onPressed: _showChatMenu),
        ],
      ),

      body: Column(children: [
        // Messages
        Expanded(
          child: msgs.isEmpty
              ? Center(child: Text(S.of(context).noMessages, style: Theme.of(context).textTheme.bodySmall))
              : ListView.builder(
                  controller:  _scrollCtrl,
                  padding:     const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  itemCount:   msgs.length,
                  itemBuilder: (_, i) {
                    final msg    = msgs[i];
                    final isMine = msg.senderId == myId;
                    final prev   = i > 0 ? msgs[i - 1] : null;
                    final showDate = prev == null ||
                        !_sameDay(DateTime.parse(msg.sentAt), DateTime.parse(prev.sentAt));
                    return Column(children: [
                      if (showDate) _DateDivider(date: DateTime.parse(msg.sentAt)),
                      _MessageBubble(msg: msg, isMine: isMine, isDark: isDark),
                    ]);
                  },
                ),
        ),

        // Emoji picker
        if (_showEmoji)
          SizedBox(
            height: 280,
            child: EmojiPicker(
              textEditingController: _textCtrl,
              config: Config(
                height: 280,
                skinToneConfig: const SkinToneConfig(),
                categoryViewConfig: const CategoryViewConfig(),
                bottomActionBarConfig: const BottomActionBarConfig(enabled: false),
                searchViewConfig: const SearchViewConfig(),
              ),
            ),
          ),

        // Input bar
        _InputBar(
          controller:   _textCtrl,
          sending:      _sending,
          showEmoji:    _showEmoji,
          onSend:       _send,
          onPickImage:  _pickImage,
          onSendMedia:  _sendMedia,
          onToggleEmoji: () => setState(() {
            _showEmoji = !_showEmoji;
            if (_showEmoji) FocusScope.of(context).unfocus();
          }),
        ),
      ]),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _lastSeen(String? iso) {
    if (iso == null) return 'Offline';
    return 'Last seen ${timeago.format(DateTime.parse(iso), locale: 'en_short')}';
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel msg;
  final bool isMine;
  final bool isDark;
  const _MessageBubble({required this.msg, required this.isMine, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final bg = isMine
        ? AppColors.darkBubbleOut
        : (isDark ? AppColors.darkBubbleIn : AppColors.lightBubbleIn);
    final textColor = isMine ? Colors.white : (isDark ? AppColors.darkText : AppColors.lightText);

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin:  const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color:        bg,
          borderRadius: BorderRadius.only(
            topLeft:     const Radius.circular(18),
            topRight:    const Radius.circular(18),
            bottomLeft:  Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4  : 18),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(.08), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Image
              if (msg.imageUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: msg.imageUrl!,
                    width:    220,
                    fit:      BoxFit.cover,
                    placeholder: (_, __) => Container(
                      height: 120, color: Colors.grey.shade300,
                      child: const Center(child: CircularProgressIndicator())),
                    errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
                  ),
                ),
                if (msg.textContent.isNotEmpty) const SizedBox(height: 6),
              ],
              // Voice
              if (msg.voiceUrl != null) ...[
                _VoiceMessage(url: msg.voiceUrl!),
                if (msg.textContent.isNotEmpty) const SizedBox(height: 6),
              ],
              // File
              if (msg.fileInfo != null) ...[
                _FileMessage(url: msg.fileInfo!['url']!, name: msg.fileInfo!['name']!),
                if (msg.textContent.isNotEmpty) const SizedBox(height: 6),
              ],
              // Text
              if (msg.textContent.isNotEmpty)
                Text(msg.textContent, style: TextStyle(color: textColor, fontSize: 15)),
              // Time + status
              const SizedBox(height: 2),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  DateFormat('HH:mm').format(DateTime.parse(msg.sentAt).toLocal()),
                  style: TextStyle(
                    fontSize: 11,
                    color:    isMine ? Colors.white70 : (isDark ? AppColors.darkTextSec : AppColors.lightTextSec),
                  ),
                ),
                if (isMine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    msg.isRead ? Icons.done_all : Icons.done,
                    size:  14,
                    color: msg.isRead ? Colors.lightBlueAccent : Colors.white70,
                  ),
                ],
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateDivider extends StatelessWidget {
  final DateTime date;
  const _DateDivider({required this.date});

  @override
  Widget build(BuildContext context) {
    final now   = DateTime.now();
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    final label = isToday ? 'Today' : DateFormat('MMMM d, y').format(date);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label,
            style: TextStyle(fontSize: 12, color: AppColors.offline)),
        ),
        const Expanded(child: Divider()),
      ]),
    );
  }
}

class _InputBar extends StatefulWidget {
  final TextEditingController controller;
  final bool      sending;
  final bool      showEmoji;
  final VoidCallback onSend;
  final VoidCallback onPickImage;
  final VoidCallback onToggleEmoji;
  final Future<void> Function(String url, String type) onSendMedia;

  const _InputBar({
    required this.controller, required this.sending,
    required this.showEmoji,  required this.onSend,
    required this.onPickImage, required this.onToggleEmoji,
    required this.onSendMedia,
  });

  @override
  State<_InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<_InputBar> {
  final _recorder   = FlutterSoundRecorder();
  bool  _recording  = false;
  bool  _hasText    = false;
  String? _recPath;
  int   _recSeconds = 0;
  Timer? _recTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final has = widget.controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  void _showAttachMenu(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E1E2E) : Colors.white;
    showModalBottomSheet(
      context: context,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2)),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _AttachItem(
                    icon: Icons.photo_library,
                    color: Colors.purple,
                    label: S.of(context).isRu ? '\u0424\u043e\u0442\u043e' : 'Photo',
                    onTap: () { Navigator.pop(context); widget.onPickImage(); },
                  ),
                  _AttachItem(
                    icon: Icons.insert_drive_file,
                    color: Colors.blue,
                    label: S.of(context).isRu ? '\u0424\u0430\u0439\u043b' : 'File',
                    onTap: () { Navigator.pop(context); _pickFile(); },
                  ),
                  _AttachItem(
                    icon: Icons.camera_alt,
                    color: Colors.red,
                    label: S.of(context).isRu ? '\u041a\u0430\u043c\u0435\u0440\u0430' : 'Camera',
                    onTap: () { Navigator.pop(context); _pickCamera(); },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCamera() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (file == null) return;
    try {
      final url = await ApiService().uploadImage(file.path);
      await widget.onSendMedia(url, 'image');
    } catch (_) {}
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
    );
    if (result == null || result.files.isEmpty) return;
    for (final file in result.files) {
      if (file.path == null) continue;
      if (file.size > 10 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${file.name}: too large (max 10 MB)')));
        continue;
      }
      try {
        final url = await ApiService().uploadFile(file.path!);
        await widget.onSendMedia(url, 'file:${file.name}');
      } catch (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send ${file.name}')));
      }
    }
  }

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) return;
    final dir  = await getTemporaryDirectory();
    _recPath   = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.openRecorder();
  await _recorder.startRecorder(toFile: _recPath!, codec: Codec.aacMP4);
    _recSeconds = 0;
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recSeconds++);
    });
    setState(() => _recording = true);
  }

  Future<void> _stopRecording() async {
    await _recorder.stopRecorder();
  await _recorder.closeRecorder();
    _recTimer?.cancel();
    setState(() => _recording = false);
    if (_recPath == null) return;
    try {
      final url = await ApiService().uploadVoice(_recPath!);
      await widget.onSendMedia(url, 'voice');
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to send voice message')));
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _recTimer?.cancel();
    _recorder.closeRecorder();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg     = isDark ? AppColors.darkSurface : AppColors.lightSurface;

    if (_recording) {
      return Container(
        color:   isDark ? AppColors.darkBg : AppColors.lightBg,
        padding: EdgeInsets.only(
          left: 16, right: 16, top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom > 0
              ? 12 : MediaQuery.of(context).padding.bottom + 12,
        ),
        child: Row(children: [
          const Icon(Icons.mic, color: Colors.red, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text(
            S.of(context).isRu ? '??????...' : 'Recording...',
            style: const TextStyle(color: Colors.red, fontSize: 15))),
          GestureDetector(
            onTap: _stopRecording,
            child: Container(
              width: 44, height: 44,
              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
              child: const Icon(Icons.stop, color: Colors.white),
            ),
          ),
        ]),
      );
    }

    return Container(
      color:   isDark ? AppColors.darkBg : AppColors.lightBg,
      padding: EdgeInsets.only(
        left: 8, right: 8, top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? 8 : MediaQuery.of(context).padding.bottom + 8,
      ),
      child: Row(children: [
        // Emoji
        IconButton(
          icon:  Icon(widget.showEmoji ? Icons.keyboard : Icons.emoji_emotions_outlined,
            color: AppColors.offline),
          onPressed: widget.onToggleEmoji,
        ),
        // Text field
        Expanded(
          child: Container(
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(24)),
            child: TextField(
              controller:  widget.controller,
              maxLines:    5,
              minLines:    1,
              textInputAction: TextInputAction.newline,
              style: TextStyle(
                color:    isDark ? AppColors.darkText : AppColors.lightText,
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText:       S.of(context).typeMessage,
                hintStyle:      TextStyle(color: AppColors.offline, fontSize: 15),
                border:         InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.attach_file, color: AppColors.offline),
                  onPressed: () => _showAttachMenu(context),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Recording timer
        if (_recording)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8,
                decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text(
                '${(_recSeconds ~/ 60).toString().padLeft(2, '0')}:${(_recSeconds % 60).toString().padLeft(2, '0')}',
                style: const TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.w500)),
            ]),
          ),
        // Send (text) or Voice (hold)
        if (_hasText || widget.sending)
          GestureDetector(
            onTap: widget.sending ? null : widget.onSend,
            child: Container(
              width: 44, height: 44,
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              child: widget.sending
                  ? const Padding(padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          )
        else
          GestureDetector(
            onLongPressStart: (_) => _startRecording(),
            onLongPressEnd:   (_) => _stopRecording(),
            child: Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: _recording ? Colors.red : AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _recording ? Icons.stop : Icons.mic,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
      ]),
    );
  }
}


class _VoiceMessage extends StatefulWidget {
  final String url;
  const _VoiceMessage({required this.url});
  @override
  State<_VoiceMessage> createState() => _VoiceMessageState();
}

class _VoiceMessageState extends State<_VoiceMessage> {
  final _player   = FlutterSoundPlayer();
  bool  _playing  = false;
  bool  _opened   = false;
  int   _position = 0; // ms
  int   _duration = 0; // ms

  @override
  void initState() {
    super.initState();
    _player.setSubscriptionDuration(const Duration(milliseconds: 100));
  }

  @override
  void dispose() {
    _player.closePlayer();
    super.dispose();
  }

  String _fmt(int ms) {
    final s = (ms / 1000).floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pausePlayer();
      setState(() => _playing = false);
    } else {
      if (!_opened) {
        await _player.openPlayer();
        _opened = true;
        _player.onProgress!.listen((e) {
          if (mounted) setState(() {
            _position = e.position.inMilliseconds;
            _duration = e.duration.inMilliseconds;
          });
        });
      }
      await _player.startPlayer(
        fromURI: widget.url,
        whenFinished: () {
          if (mounted) setState(() { _playing = false; _position = 0; });
        },
      );
      setState(() => _playing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration > 0 ? _position / _duration : 0.0;
    final timeStr  = _duration > 0 ? _fmt(_duration - _position) : '00:00';

    return GestureDetector(
      onTap: _toggle,
      child: SizedBox(
        width: 200,
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress.toDouble(),
                    backgroundColor: Colors.white30,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                    minHeight: 3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(timeStr, style: const TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _FileMessage extends StatelessWidget {
  final String url;
  final String name;
  const _FileMessage({required this.url, required this.name});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        try { await launchUrl(Uri.parse(url)); } catch (_) {}
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.insert_drive_file, color: AppColors.primary, size: 28),
          const SizedBox(width: 8),
          Flexible(child: Text(name,
            style: const TextStyle(fontSize: 14, decoration: TextDecoration.underline),
            overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }
}


class _WaveformPainter extends CustomPainter {
  final double  progress;
  final String  url;
  late final List<double> _bars;

  _WaveformPainter({required this.progress, required this.url})
      : _bars = _generateBars(url);

  static List<double> _generateBars(String url) {
    final rng  = math.Random(url.hashCode);
    return List.generate(40, (_) => 0.15 + rng.nextDouble() * 0.85);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final total    = _bars.length;
    final played   = (progress * total).floor();
    final barW     = size.width / total;
    final halfH    = size.height / 2;

    for (int i = 0; i < total; i++) {
      final h      = _bars[i] * halfH;
      final x      = i * barW + barW / 2;
      final color  = i < played
          ? AppColors.primary
          : Colors.grey.withOpacity(0.4);
      final paint  = Paint()
        ..color        = color
        ..strokeWidth  = barW * 0.6
        ..strokeCap    = StrokeCap.round;
      canvas.drawLine(Offset(x, halfH - h), Offset(x, halfH + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) => old.progress != progress;
}

class _AttachItem extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   label;
  final VoidCallback onTap;
  const _AttachItem({required this.icon, required this.color, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]),
    );
  }
}

