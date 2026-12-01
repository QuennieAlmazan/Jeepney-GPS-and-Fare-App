import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:jeepfare/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'jeepfare-full-name': 'PWA Layout'});
    PackageInfo.setMockInitialValues(appName: 'JeepFare', packageName: 'app.lagunago.jeepfare', version: '1.0.4', buildNumber: '5', buildSignature: '');
  });
  for (final size in [const Size(375,667), const Size(390,844), const Size(844,390), const Size(768,1024), const Size(1024,768)]) {
    testWidgets('Apple viewport ${size.width}x${size.height} has no layout errors', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final page in ['splash', 'planner', 'profile']) {
        await tester.pumpWidget(JeepFareApp(key: ValueKey(page), initialPage: page));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$page at $size');
      }
    });
  }
}
