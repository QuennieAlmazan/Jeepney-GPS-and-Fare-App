import 'dart:ui' show Size;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:jeepfare/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'JeepFare',
      packageName: 'app.lagunago.jeepfare',
      version: '1.0.4',
      buildNumber: '2005',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({
      'jeepfare-full-name': 'History Test',
      'jeepfare-trip-history':
          '[{"id":"test-trip","from":"Bay, Laguna","to":"Calauan, Laguna","searchedAt":"2026-12-01T01:00:00.000Z","farePhp":18.0,"saved":false}]',
    });
  });

  testWidgets(
      'Profile keeps trip stats and shows actual version without download or rating',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JeepFareApp(initialPage: 'profile'));
    await tester.pumpAndSettle();
    expect(find.text('Download JeepFare APK'), findsNothing);
    expect(find.text('Download JeepFare'), findsNothing);
    expect(find.text('Share Download Link'), findsNothing);
    expect(find.text('App rating'), findsNothing);
    expect(find.text('Total trips'), findsOneWidget);
    expect(find.text('Fares tracked'), findsOneWidget);
    expect(find.text('Log out'), findsOneWidget);
    expect(find.textContaining('JeepFare v1.0.4 (build 2005)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('JeepFare app starts', (WidgetTester tester) async {
    await tester.pumpWidget(const JeepFareApp());
    await tester.pumpAndSettle();

    expect(find.text('JeepFare'), findsWidgets);
  });

  testWidgets('History detail sheet has MaterialLocalizations and works',
      (WidgetTester tester) async {
    await tester.pumpWidget(const JeepFareApp(initialPage: 'history'));
    await tester.pumpAndSettle();

    expect(find.text('Trip History'), findsOneWidget);
    expect(find.textContaining('Bay'), findsOneWidget);
    await tester.tap(find.textContaining('Bay'));
    await tester.pumpAndSettle();

    expect(find.text('Trip details'), findsOneWidget);
    expect(find.text('Save trip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile and Home tabs can be switched repeatedly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JeepFareApp(initialPage: 'profile'));
    await tester.pump(const Duration(milliseconds: 300));

    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('MY ACCOUNT'), findsOneWidget);
      final profileError = tester.takeException();
      expect(profileError?.toString() ?? '',
          isNot(contains('_dependents.isEmpty')));

      await tester.tap(find.text('Home').last);
      await tester.pump(const Duration(milliseconds: 250));
      final homeError = tester.takeException();
      expect(
          homeError?.toString() ?? '', isNot(contains('_dependents.isEmpty')));

      await tester.tap(find.text('Profile').last);
      await tester.pump(const Duration(milliseconds: 250));
      final returnError = tester.takeException();
      expect(returnError?.toString() ?? '',
          isNot(contains('_dependents.isEmpty')));
    }
  });

  testWidgets('Profile save actions keep Material ink and routes attached',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const JeepFareApp(initialPage: 'profile'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit display name'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Default passenger').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Student'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('jeepfare-default-passenger'), 'Student');
  });
}
