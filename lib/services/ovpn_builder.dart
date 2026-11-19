// Builds an OpenVPN .ovpn profile at runtime, mirroring the exact template the
// official app assembles in OpenVPNFragment.startVpn():
//   client / remote HOST PORT tcp-client / dev tun / sndbuf 0 / rcvbuf 0 /
//   socket-flags TCP_NODELAY / auth-user-pass / verb 1 / connect-retry-max 5 /
//   connect-retry 3 / resolv-retry 3 / persist-key / persist-tun /
//   inline auth-user-pass, cert, key, ca blocks.
//
// The Fort-Funston client cert/key/CA are NOT hard-coded here; the caller
// supplies them (e.g. from secure storage or the user's imported profile).
class OvpnBuilder {
  static String build({
    required String remoteHost,
    int port = 1194,
    String proto = 'tcp-client',
    required String username,
    required String password,
    required String ca,
    required String cert,
    required String key,
  }) {
    final b = StringBuffer()
      ..writeln('client')
      ..writeln('remote $remoteHost $port $proto')
      ..writeln('dev tun')
      ..writeln('sndbuf 0')
      ..writeln('rcvbuf 0')
      ..writeln('socket-flags TCP_NODELAY')
      ..writeln('auth-user-pass')
      ..writeln('verb 1')
      ..writeln('connect-retry-max 5')
      ..writeln('connect-retry 3')
      ..writeln('resolv-retry 3')
      ..writeln('persist-key')
      ..writeln('persist-tun')
      ..writeln('<auth-user-pass>')
      ..writeln(username)
      ..writeln(password)
      ..writeln('</auth-user-pass>')
      ..writeln('<cert>')
      ..writeln(cert.trim())
      ..writeln('</cert>')
      ..writeln('<key>')
      ..writeln(key.trim())
      ..writeln('</key>')
      ..writeln('<ca>')
      ..writeln(ca.trim())
      ..writeln('</ca>');
    return b.toString();
  }
}
