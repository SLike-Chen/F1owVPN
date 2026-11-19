import 'ikev2_profile.dart';
import 'protocol_type.dart';
import 'tunnel_config.dart';

/// A parsed user config held in app state and fed to the matching backend.
class AppConfig {
  final String name;
  final ProtocolType protocol;
  final String detail;
  final bool ok;
  final List<String> errors;
  final WireGuardConfig? wireGuard;
  final OpenVpnConfig? openVpn;
  final Ikev2Profile? ikev2;

  const AppConfig({
    required this.name,
    required this.protocol,
    required this.detail,
    required this.ok,
    this.errors = const [],
    this.wireGuard,
    this.openVpn,
    this.ikev2,
  });
}
