import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rolling one-second samples plus the totals reported by the tunnel.
class TrafficHistory {
  const TrafficHistory({
    this.upload = const [],
    this.download = const [],
    this.totalUploadBytes = 0,
    this.totalDownloadBytes = 0,
  });

  final List<int> upload;
  final List<int> download;
  final int totalUploadBytes;
  final int totalDownloadBytes;

  int peakOf(bool upload) =>
      (upload ? this.upload : download).fold(0, (a, b) => a > b ? a : b);
}

final trafficHistoryProvider =
    NotifierProvider<TrafficHistoryController, TrafficHistory>(
  TrafficHistoryController.new,
);

class TrafficHistoryController extends Notifier<TrafficHistory> {
  static const int maxSamples = 48;

  @override
  TrafficHistory build() => const TrafficHistory();

  void reset() => state = const TrafficHistory();

  void record({
    required int uploadBytesPerSec,
    required int downloadBytesPerSec,
    int? totalUploadBytes,
    int? totalDownloadBytes,
  }) {
    final up = List<int>.of(state.upload)..add(uploadBytesPerSec);
    final down = List<int>.of(state.download)..add(downloadBytesPerSec);
    if (up.length > maxSamples) up.removeRange(0, up.length - maxSamples);
    if (down.length > maxSamples) {
      down.removeRange(0, down.length - maxSamples);
    }
    state = TrafficHistory(
      upload: UnmodifiableListView(up),
      download: UnmodifiableListView(down),
      totalUploadBytes:
          totalUploadBytes ?? state.totalUploadBytes + uploadBytesPerSec,
      totalDownloadBytes:
          totalDownloadBytes ?? state.totalDownloadBytes + downloadBytesPerSec,
    );
  }
}
