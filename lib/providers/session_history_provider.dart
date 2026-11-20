import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/connection_state.dart';
import '../models/node_localization.dart';
import 'app_providers.dart';

/// One completed or currently-running tunnel session.
class ConnectionActivity {
  const ConnectionActivity({
    required this.startedAt,
    required this.nodeName,
    required this.protocol,
    required this.duration,
    required this.uploadBytes,
    required this.downloadBytes,
    this.endedAt,
    this.failed = false,
  });

  final DateTime startedAt;
  final DateTime? endedAt;
  final String nodeName;
  final String protocol;
  final Duration duration;
  final int uploadBytes;
  final int downloadBytes;
  final bool failed;

  bool get active => endedAt == null;
  int get totalBytes => uploadBytes + downloadBytes;

  ConnectionActivity copyWith({
    DateTime? endedAt,
    Duration? duration,
    int? uploadBytes,
    int? downloadBytes,
    bool? failed,
  }) => ConnectionActivity(
    startedAt: startedAt,
    nodeName: nodeName,
    protocol: protocol,
    duration: duration ?? this.duration,
    uploadBytes: uploadBytes ?? this.uploadBytes,
    downloadBytes: downloadBytes ?? this.downloadBytes,
    endedAt: endedAt ?? this.endedAt,
    failed: failed ?? this.failed,
  );

  Map<String, dynamic> toJson() => {
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt?.toIso8601String(),
    'nodeName': nodeName,
    'protocol': protocol,
    'durationMs': duration.inMilliseconds,
    'uploadBytes': uploadBytes,
    'downloadBytes': downloadBytes,
    'failed': failed,
  };

  static ConnectionActivity? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final started = DateTime.tryParse('${value['startedAt'] ?? ''}');
    if (started == null) return null;
    return ConnectionActivity(
      startedAt: started,
      endedAt: DateTime.tryParse('${value['endedAt'] ?? ''}'),
      nodeName: '${value['nodeName'] ?? '未知节点'}',
      protocol: '${value['protocol'] ?? 'VPN'}',
      duration: Duration(
        milliseconds: (value['durationMs'] as num?)?.toInt() ?? 0,
      ),
      uploadBytes: (value['uploadBytes'] as num?)?.toInt() ?? 0,
      downloadBytes: (value['downloadBytes'] as num?)?.toInt() ?? 0,
      failed: value['failed'] == true,
    );
  }
}

class SessionHistory {
  const SessionHistory({this.records = const []});

  final List<ConnectionActivity> records;
}

final sessionHistoryProvider =
    NotifierProvider<SessionHistoryController, SessionHistory>(
      SessionHistoryController.new,
    );

class SessionHistoryController extends Notifier<SessionHistory> {
  static const _prefKey = 'pref.connectionHistory';
  static const _maxRecords = 20;

  final List<ConnectionActivity> _completed = [];
  ConnectionActivity? _active;

  @override
  SessionHistory build() {
    ref.listen<ConnectionSnapshot>(connectionProvider, _onSnapshot);
    unawaited(_restore());
    return const SessionHistory();
  }

  void _onSnapshot(ConnectionSnapshot? previous, ConnectionSnapshot next) {
    final wasConnected = previous?.status == ConnectionStatus.connected;
    final now = DateTime.now();
    if (next.status == ConnectionStatus.connected) {
      if (!wasConnected || _active == null) {
        _active = ConnectionActivity(
          startedAt: now,
          nodeName: _nodeName(),
          protocol: next.protocol ?? ref.read(protocolProvider).label,
          duration: next.duration,
          uploadBytes: next.totalUploadBytes,
          downloadBytes: next.totalDownloadBytes,
        );
      } else {
        _active = _active!.copyWith(
          duration: next.duration,
          uploadBytes: next.totalUploadBytes,
          downloadBytes: next.totalDownloadBytes,
        );
      }
      _publish();
      return;
    }

    if (wasConnected && _active != null) {
      final previous = _active!;
      final elapsed = now.difference(previous.startedAt);
      final upload = next.totalUploadBytes > previous.uploadBytes
          ? next.totalUploadBytes
          : previous.uploadBytes;
      final download = next.totalDownloadBytes > previous.downloadBytes
          ? next.totalDownloadBytes
          : previous.downloadBytes;
      _finish(
        previous.copyWith(
          endedAt: now,
          duration: next.duration > previous.duration ? next.duration : elapsed,
          uploadBytes: upload,
          downloadBytes: download,
        ),
      );
      return;
    }

    final wasConnecting =
        previous?.status == ConnectionStatus.connecting ||
        previous?.status == ConnectionStatus.reconnecting;
    if (wasConnecting && next.status == ConnectionStatus.error) {
      _prepend(
        ConnectionActivity(
          startedAt: now,
          endedAt: now,
          nodeName: _nodeName(),
          protocol: next.protocol ?? ref.read(protocolProvider).label,
          duration: Duration.zero,
          uploadBytes: 0,
          downloadBytes: 0,
          failed: true,
        ),
      );
    }
  }

  String _nodeName() {
    final node = ref.read(activeNodeProvider) ?? ref.read(selectedNodeProvider);
    return node == null ? '未选择节点' : localizedNodeName(node);
  }

  void _finish(ConnectionActivity record) {
    _active = null;
    _prepend(record);
  }

  void _prepend(ConnectionActivity record) {
    _completed.insert(0, record);
    if (_completed.length > _maxRecords) {
      _completed.removeRange(_maxRecords, _completed.length);
    }
    _publish();
    unawaited(_persist());
  }

  void _publish() {
    final records = <ConnectionActivity>[];
    if (_active != null) records.add(_active!);
    records.addAll(_completed);
    state = SessionHistory(records: records);
  }

  Future<void> _restore() async {
    try {
      final raw = await ref.read(storageServiceProvider).readPref(_prefKey);
      if (raw == null || raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final restored = decoded
          .map(ConnectionActivity.fromJson)
          .whereType<ConnectionActivity>()
          .where((item) => !item.active)
          .toList(growable: false);
      final known = _completed
          .map((item) => item.startedAt.microsecondsSinceEpoch)
          .toSet();
      _completed.addAll(
        restored.where(
          (item) => !known.contains(item.startedAt.microsecondsSinceEpoch),
        ),
      );
      _completed.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      if (_completed.length > _maxRecords) {
        _completed.removeRange(_maxRecords, _completed.length);
      }
      _publish();
    } catch (_) {
      // History is a convenience; a secure-storage failure must never block UI.
    }
  }

  Future<void> _persist() async {
    try {
      await ref
          .read(storageServiceProvider)
          .savePref(
            _prefKey,
            jsonEncode(_completed.map((item) => item.toJson()).toList()),
          );
    } catch (_) {
      // Keep the in-memory list when persistence is unavailable.
    }
  }
}

String formatActivityDuration(Duration duration) {
  final seconds = duration.inSeconds;
  if (seconds < 1) return '不足 1 秒';
  if (seconds < 60) return '$seconds 秒';
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final rest = seconds.remainder(60);
  if (hours > 0) {
    return '$hours 小时 ${minutes.toString().padLeft(2, '0')} 分';
  }
  return '$minutes 分 ${rest.toString().padLeft(2, '0')} 秒';
}

String formatActivityBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(mb >= 100 ? 0 : 1)} MB';
}
