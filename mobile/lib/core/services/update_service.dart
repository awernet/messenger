import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';

class UpdateInfo {
  final String version;
  final String apkUrl;
  final String releaseNotes;
  final bool   required;
  const UpdateInfo({required this.version, required this.apkUrl, required this.releaseNotes, required this.required});
}

class UpdateService {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  Future<UpdateInfo?> checkForUpdate() async {
    try {
      final resp = await Dio().get('https://chat.trydev.tech/api/version');
      if (resp.statusCode != 200) return null;
      final data       = resp.data['data'];
      final serverVer  = data['version'] as String;
      final apkUrl     = data['apkUrl']  as String? ?? '';
      if (apkUrl.isEmpty) return null;
      final info       = await PackageInfo.fromPlatform();
      if (_isNewer(serverVer, info.version)) {
        return UpdateInfo(
          version:      serverVer,
          apkUrl:       apkUrl,
          releaseNotes: data['releaseNotes'] as String? ?? '',
          required:     data['required']     as bool?   ?? false,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) async {
    if (!context.mounted) return;
    await showDialog(context: context, barrierDismissible: !info.required, builder: (_) => _UpdateDialog(info: info));
  }

  Future<void> downloadAndInstall(UpdateInfo info, {void Function(double)? onProgress}) async {
    final dir  = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final path = '${dir.path}/messenger-update.apk';
    await Dio().download(info.apkUrl, path, onReceiveProgress: (r, t) { if (t > 0) onProgress?.call(r / t); });
    await OpenFilex.open(path);
  }

  bool _isNewer(String server, String current) {
    final s = server.split('.').map(int.parse).toList();
    final c = current.split('.').map(int.parse).toList();
    while (s.length < 3) s.add(0);
    while (c.length < 3) c.add(0);
    for (int i = 0; i < 3; i++) {
      if (s[i] > c[i]) return true;
      if (s[i] < c[i]) return false;
    }
    return false;
  }
}

class _UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  const _UpdateDialog({required this.info});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress;
  bool    _downloading = false;
  String? _error;

  Future<void> _download() async {
    setState(() { _downloading = true; _error = null; });
    try {
      await UpdateService().downloadAndInstall(widget.info, onProgress: (p) => setState(() => _progress = p));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      setState(() { _error = 'Download failed. Try again.'; _downloading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(children: [
        Icon(Icons.system_update, color: Color(0xFF5865F2)),
        SizedBox(width: 8),
        Text('Update available'),
      ]),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Version ${widget.info.version} is available.', style: const TextStyle(fontWeight: FontWeight.w500)),
        if (widget.info.releaseNotes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(widget.info.releaseNotes, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        ],
        if (_downloading) ...[
          const SizedBox(height: 16),
          LinearProgressIndicator(value: _progress, color: const Color(0xFF5865F2)),
          const SizedBox(height: 8),
          Text(_progress != null ? '${(_progress! * 100).toInt()}%' : 'Preparing...', style: const TextStyle(fontSize: 12)),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
        ],
      ]),
      actions: [
        if (!widget.info.required && !_downloading)
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later')),
        if (!_downloading)
          ElevatedButton(
            onPressed: _download,
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5865F2), foregroundColor: Colors.white),
            child: const Text('Update now'),
          ),
      ],
    );
  }
}
