/// Accept only public HTTPS distribution URLs. No credentials or local hosts.
Uri? publicDownloadUri(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  final host = uri.host.toLowerCase().replaceAll('[', '').replaceAll(']', '');
  if (!host.contains('.') ||
      host.endsWith('.local') ||
      host.endsWith('.localhost') ||
      host.endsWith('.internal') ||
      host.contains(':')) {
    return null;
  }
  final parts = host.split('.').map(int.tryParse).toList();
  if (parts.length == 4 && parts.every((part) => part != null)) {
    final a = parts[0]!, b = parts[1]!;
    if (parts.any((p) => p! > 255) ||
        a == 0 ||
        a == 10 ||
        a == 127 ||
        a >= 224 ||
        (a == 169 && b == 254) ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        (a == 100 && b >= 64 && b <= 127)) {
    return null;
  }
  }
  return uri;
}
