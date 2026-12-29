import 'ai_models.dart';

/// Strict URL scheme & host validator for BYOK cloud and local Ollama endpoints.
abstract final class ByokUrlValidator {
  static const Set<String> _loopbackHosts = <String>{
    'localhost',
    '127.0.0.1',
    '::1',
    '[::1]',
    '10.0.2.2',
  };

  /// Validates [rawUrl] for [provider] and returns the normalized [Uri].
  ///
  /// Throws [AiClientException] with `code: 'insecureUrl'` on disallowed hosts
  /// or schemes.
  static Uri validateEndpoint(
    String rawUrl, {
    required AiProviderKind provider,
    bool allowInsecureForTests = false,
  }) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw AiClientException(
        code: 'insecureUrl',
        message: 'Invalid AI endpoint URL: "$trimmed".',
      );
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      throw AiClientException(
        code: 'insecureUrl',
        message: 'Only HTTPS (or local HTTP for Ollama) URLs are supported.',
      );
    }

    if (scheme == 'https' || allowInsecureForTests) {
      return uri;
    }

    if (provider != AiProviderKind.ollama) {
      throw AiClientException(
        code: 'insecureUrl',
        message: '${provider.label} requires an HTTPS endpoint.',
      );
    }

    final host = uri.host.toLowerCase();
    if (isAllowedLocalOllamaHost(host)) {
      return uri;
    }

    throw AiClientException(
      code: 'insecureUrl',
      message:
          'Plain HTTP Ollama URLs are limited to localhost, .local mDNS, or private RFC-1918 LAN addresses. Use HTTPS for public hosts.',
    );
  }

  /// True for loopback, `.local` mDNS, or RFC-1918 IPv4 hosts.
  static bool isAllowedLocalOllamaHost(String rawHost) {
    final host = rawHost.trim().toLowerCase();
    if (host.isEmpty) return false;
    if (_loopbackHosts.contains(host)) return true;
    if (host.endsWith('.local')) return true;

    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = <int>[];
    for (final p in parts) {
      final v = int.tryParse(p);
      if (v == null || v < 0 || v > 255) return false;
      octets.add(v);
    }
    // 10.0.0.0/8
    if (octets[0] == 10) return true;
    // 172.16.0.0/12
    if (octets[0] == 172 && octets[1] >= 16 && octets[1] <= 31) return true;
    // 192.168.0.0/16
    if (octets[0] == 192 && octets[1] == 168) return true;
    // 127.0.0.0/8
    if (octets[0] == 127) return true;
    return false;
  }

  static String normalizeBaseUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
