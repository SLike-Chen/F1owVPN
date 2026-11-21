import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ip_geo.dart';
import '../services/network_probe.dart';
import 'app_providers.dart';

/// Snapshot behind the hero card: the address currently in use, whether the
/// lookup is still running and whether it failed.
class ExitProbeState {
  const ExitProbeState({
    this.endpoint,
    this.loading = false,
    this.failed = false,
    this.host,
  });

  final IpEndpoint? endpoint;
  final bool loading;
  final bool failed;
  final String? host;

  ExitProbeState copyWith({
    IpEndpoint? endpoint,
    bool? loading,
    bool? failed,
    String? host,
  }) => ExitProbeState(
    endpoint: endpoint ?? this.endpoint,
    loading: loading ?? this.loading,
    failed: failed ?? this.failed,
    host: host ?? this.host,
  );
}

final exitProbeProvider = NotifierProvider<ExitProbeController, ExitProbeState>(
  ExitProbeController.new,
);

/// Overridden to false by widget tests so a real address lookup never leaks
/// into the test clock.
final ipProbeEnabledProvider = Provider<bool>((ref) => true);

class ExitProbeController extends Notifier<ExitProbeState> {
  int _generation = 0;
  DateTime? _resolvedAt;

  @override
  ExitProbeState build() => const ExitProbeState();

  /// Resolves the address for [host] (a node) or for the device itself when
  /// [host] is null. Results are cached for 30 s so a rebuild storm does not
  /// hammer the lookup providers.
  Future<void> refresh({
    String? host,
    String? latencyHost,
    bool force = false,
  }) async {
    if (!ref.read(ipProbeEnabledProvider)) return;
    final target = (host == null || host.trim().isEmpty) ? null : host.trim();
    final probeHost = (latencyHost == null || latencyHost.trim().isEmpty)
        ? target
        : latencyHost.trim();
    final previousHost = state.host;
    final previousEndpoint = state.endpoint;
    final age = _resolvedAt == null
        ? const Duration(days: 1)
        : DateTime.now().difference(_resolvedAt!);
    if (!force &&
        state.endpoint != null &&
        state.host == target &&
        age < const Duration(seconds: 30)) {
      return;
    }
    final generation = ++_generation;
    state = previousHost == target
        ? state.copyWith(loading: true, failed: false, host: target)
        : ExitProbeState(loading: true, host: target);
    var latency = probeHost == null
        ? await probeTcpLatency(
            '1.1.1.1',
            port: 443,
            timeout: const Duration(seconds: 4),
          )
        : await probeTcpLatency(
            probeHost,
            port: 443,
            timeout: const Duration(seconds: 4),
          );
    if (latency == null && probeHost != null) {
      // The first probe often races the radio coming back after a tunnel
      // teardown; one short retry avoids a permanently blank quality chip.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      latency = await probeTcpLatency(
        probeHost,
        port: 443,
        timeout: const Duration(seconds: 4),
      );
    }
    final endpoint = await lookupIpEndpoint(target);
    if (generation != _generation) return; // a newer lookup superseded this one
    if (probeHost != null &&
        latency != null &&
        (latencyPortFor(ref.read(protocolProvider)) ?? 443) == 443) {
      ref.read(nodesProvider.notifier).updateLatency(probeHost, latency);
    }
    if (endpoint == null) {
      state = ExitProbeState(
        // Keep the last good value only when it describes the same host;
        // otherwise the card would show the local carrier while connected to
        // a Tokyo node.
        endpoint: previousHost == target ? previousEndpoint : null,
        loading: false,
        failed: true,
        host: target,
      );
      _resolvedAt = DateTime.now();
      return;
    }
    state = ExitProbeState(
      endpoint: endpoint.withLatency(latency),
      loading: false,
      failed: false,
      host: target,
    );
    _resolvedAt = DateTime.now();
  }

  /// Drops cached data when the tunnel changes state.
  void clear() {
    _generation++;
    _resolvedAt = null;
    state = const ExitProbeState();
  }
}
