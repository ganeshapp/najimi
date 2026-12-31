import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/main.dart';
import 'package:najimi/model.dart';
import 'package:najimi/player.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lessons = decodeLessons(File('assets/course.json').readAsStringSync());
  Future<Library> launch(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 842);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final lib = Library(
      lessons,
      await SharedPreferences.getInstance(),
      Player(),
    );
    await tester.pumpWidget(Najimi(library: lib));
    await tester.pumpAndSettle();
    return lib;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final item = find.text(text).hitTestable().first;
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  testWidgets('Shanghai home, lesson modes and compact layout', (tester) async {
    await launch(tester, width: 340);
    expect(find.text('The desk by the window'), findsOneWidget);
    await tap(tester, 'The desk by the window');
    await tap(tester, 'Review');
    await tap(tester, 'Take a role');
    await tap(tester, 'Chapters');
    expect(find.text('Take the replies'), findsOneWidget);
  });
  testWidgets('A line can be saved, searched without tones, and swiped past', (
    tester,
  ) async {
    final lib = await launch(tester);
    await tap(tester, 'Read');
    await tester.tap(find.byTooltip('Save').first);
    await tester.pumpAndSettle();
    expect(lib.saved, contains('zh1-01/s01'));
    await tester.enterText(find.byType(TextField), 'ni hao');
    await tester.pumpAndSettle();
    expect(find.text('你好！'), findsWidgets);
    await tap(tester, 'Swipe cards');
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 900);
    await tester.pumpAndSettle();
    expect(find.textContaining('2 OF ').hitTestable(), findsOneWidget);
  });
  testWidgets('Course choice is independent of saves and quiz progress', (
    tester,
  ) async {
    final lib = await launch(tester);
    await tap(tester, 'Mandarin 1');
    await tap(tester, 'Seoul');
    expect(lib.track, 'ko1');
    expect(lib.prefs.getString('track'), 'ko1');
    await tap(tester, 'Practise');
    final q = lib.course.first.practice.first;
    final options = maps(q['choices']);
    await tap(tester, options.firstWhere((a) => !a['correct'])['text']);
    expect(lib.passed, isEmpty);
    final answer = find.text(options.firstWhere((a) => a['correct'])['text']);
    await tester.ensureVisible(answer);
    await tester.tap(answer);
    await tester.pumpAndSettle();
    expect(lib.passed, contains(q['id']));
  });
  testWidgets('Lesson search, grammar, saved lines and downloads', (
    tester,
  ) async {
    final lib = await launch(tester);
    await tap(tester, 'Lessons');
    await tester.enterText(find.byType(TextField), 'lift');
    await tester.pumpAndSettle();
    expect(find.text('Hold the lift'), findsOneWidget);
    await tap(tester, 'Explore');
    await tap(tester, 'Grammar');
    await tester.tap(find.byTooltip('Save').first);
    await tester.pumpAndSettle();
    expect(lib.saved, contains('zh1-01/g1'));
    await tap(tester, 'You');
    await tap(tester, 'Downloads');
    expect(find.text('No downloads'), findsOneWidget);
  });
}
