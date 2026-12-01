import 'package:flutter_test/flutter_test.dart';
import 'package:jeepfare/download_config.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  test('reject missing, insecure and private download URLs', () {
    for (final value in [
      '',
      '/file.apk',
      'file:///app.apk',
      'http://jeepfare.com',
      'https://localhost',
      'https://10.1.2.3/a',
      'https://192.168.1.1/a',
      'https://172.20.1.1/a',
      'https://169.254.1.1',
      'https://[::1]',
      'https://user:pass@jeepfare.com'
    ]) {
      expect(publicDownloadUri(value), isNull, reason: value);
    }
  });
  test('QR encodes the configured HTTPS page and changes with URL', () {
    // Reserved domains are test fixtures only; never shipped as configuration.
    for (final value in [
      'https://download.example.org/download/',
      'https://download.example.org/new/'
    ]) {
      final uri = publicDownloadUri(value)!;
      final result = QrValidator.validate(
          data: uri.toString(),
          version: QrVersions.auto,
          errorCorrectionLevel: QrErrorCorrectLevel.M);
      expect(result.status, QrValidationStatus.valid);
      expect(uri.toString(), value);
    }
  });
}
