import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/main.dart';
import 'package:najimi/model.dart';
import 'package:najimi/player.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ReturningPlayer extends Player {
  @override
  Bookmark bookmark(Lesson lesson, [Mode selected = Mode.guided]) {
    if (lesson.id == 'ja2-07' && selected == Mode.guided) {
      return Bookmark(
        positionMs: 1200000,
        durationMs: lesson.durationMs,
        lastPlayed: 123,
      );
    }
    return super.bookmark(lesson, selected);
  }
}

class _UpdatingPlayer extends Player {
  String? updated;
  @override
  bool hasAudio(Lesson lesson) => lesson.id == 'zh1-01';

  @override
  bool installed(Lesson lesson) => lesson.id == updated;

  @override
  int storedBytes(Lesson lesson) => hasAudio(lesson) ? 10000000 : 0;

  @override
  Future<void> download(Lesson lesson) async {
    updated = lesson.id;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lessons = decodeLessons(File('assets/course.json').readAsStringSync());
  Future<Library> launch(
    WidgetTester tester, {
    double width = 390,
    Player? player,
  }) async {
    tester.view.physicalSize = Size(width, 842);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final lib = Library(
      lessons,
      await SharedPreferences.getInstance(),
      player ?? Player(),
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
    await tap(tester, 'Korean');
    await tap(tester, 'First encounters');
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

  testWidgets('new voices can be installed from Downloads on a narrow screen', (
    tester,
  ) async {
    final player = _UpdatingPlayer();
    final lib = await launch(tester, width: 340, player: player);
    final lesson = lib.next;
    final key = refKey(lesson, lesson.references.first);
    lib.mark(key);
    expect(find.textContaining('Update & play'), findsOneWidget);
    await tap(tester, 'You');
    await tap(tester, 'Downloads');
    expect(find.textContaining('Update for new voices'), findsOneWidget);
    expect(find.byTooltip('Remove audio'), findsOneWidget);
    await tester.tap(find.byTooltip('Update lesson 1').hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Update for new voices'), findsNothing);
    expect(player.installed(lesson), isTrue);
    expect(lib.saved, contains(key));
    expect(find.byTooltip('Remove audio'), findsOneWidget);
  });

  testWidgets('all eleven courses are reachable on a narrow screen', (
    tester,
  ) async {
    final lib = await launch(tester, width: 340);
    for (final t in tracks) {
      await tester.tap(find.byType(CourseButton).hitTestable().first);
      await tester.pumpAndSettle();
      await tap(tester, language(t));
      final choice = find.text(storyName(t)).last;
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(lib.track, t);
      expect(lib.next.id, lessonId(t, 1));
      expect(find.text(lib.course.first.title), findsOneWidget);
    }
  });
  testWidgets(
    'a learner in Seoul can look up a Busan phrase from another level',
    (tester) async {
      final lib = await launch(tester);
      lib.choose('ko5');
      await tester.pumpAndSettle();
      await tap(tester, 'Explore');
      final filter = find.text('All levels');
      await tester.ensureVisible(filter);
      await tester.pumpAndSettle();
      await tester.tap(filter);
      await tester.pumpAndSettle();
      final line = lib.byId['ko2-01']!.byId['s01']!['ko'] as String;
      await tester.enterText(find.byType(TextField), line);
      await tester.pumpAndSettle();
      expect(find.text(line), findsWidgets);
      expect(lib.track, 'ko5');
      expect(find.textContaining('L2  ·  01'), findsOneWidget);
    },
  );
  testWidgets(
    'crossing into the next course keeps the previous course intact',
    (tester) async {
      final lib = await launch(tester);
      lib.choose('ko3');
      await tester.pumpAndSettle();
      final old = lib.course.last;
      lib.mark(refKey(old, old.references.first));
      openLesson(tester.element(find.byType(Home)), old);
      await tester.pumpAndSettle();
      final next = find.text(storyName('ko4'));
      await tester.scrollUntilVisible(
        next,
        240,
        scrollable:
            find
                .descendant(
                  of: find.byType(LessonPage),
                  matching: find.byType(Scrollable),
                )
                .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(lib.track, 'ko4');
      expect(lib.saved, contains(refKey(old, old.references.first)));
      expect(lib.prefs.getString('track'), 'ko4');
      expect(find.text(lib.course.first.title), findsOneWidget);
    },
  );

  testWidgets(
    'a Level 1 refresher leads back to the in-progress Level 2 lesson',
    (tester) async {
      final lib = await launch(tester, player: _ReturningPlayer());
      lib.choose('ja1');
      await tester.pumpAndSettle();
      final old = lib.course.last;
      final current = lib.byId['ja2-07']!;
      openLesson(tester.element(find.byType(Home)), old);
      await tester.pumpAndSettle();
      final next = find.text(storyName('ja2'));
      await tester.scrollUntilVisible(
        next,
        240,
        scrollable:
            find
                .descendant(
                  of: find.byType(LessonPage),
                  matching: find.byType(Scrollable),
                )
                .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(lib.next.id, current.id);
      expect(find.text(current.title), findsOneWidget);
      expect(lib.player.bookmark(current).positionMs, 1200000);
    },
  );

  for (final second in ['zh2', 'ja2', 'es2']) {
    testWidgets('search both levels from $second without moving the bookmark', (
      tester,
    ) async {
      final lib = await launch(tester, width: 340);
      final first = '${languageCode(second)}1';
      lib.choose(second);
      await tester.pumpAndSettle();
      final current = lib.next;
      final line = lib.byId[lessonId(first, 1)]!.byId['s01']!;
      await tap(tester, 'Explore');
      final filter = find.widgetWithText(FilterChip, 'All levels');
      expect(filter, findsOneWidget);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), line['ko']);
      await tester.pumpAndSettle();
      expect(find.textContaining('L1  ·  01'), findsOneWidget);
      expect(find.text(line['ko']), findsWidgets);
      expect(lib.next.id, current.id);
      expect(lib.prefs.getString('track'), second);
    });
  }

  testWidgets('rōmaji and pinyin have separate switches across the app', (
    tester,
  ) async {
    final lib = await launch(tester, width: 340);
    await tap(tester, 'Mandarin 1');
    await tap(tester, 'Japanese');
    await tap(tester, storyName('ja1'));
    expect(lib.track, 'ja1');
    expect(lib.showReading(lib.next), isTrue);
    await tap(tester, 'Explore');
    expect(find.text('All levels'), findsOneWidget);
    expect(find.text('Konnichiwa.'), findsWidgets);
    await tester.tap(find.byTooltip('Reading settings').hitTestable().first);
    await tester.pumpAndSettle();
    await tap(tester, 'Rōmaji');
    expect(lib.setting('romaji'), isFalse);
    expect(lib.setting('pinyin'), isTrue);
    Navigator.pop(tester.element(find.text('Reading help')));
    await tester.pumpAndSettle();
    expect(find.text('Konnichiwa.'), findsNothing);
    await tester.enterText(find.byType(TextField), 'hajimemashite');
    await tester.pumpAndSettle();
    expect(find.text('こんにちは。はじめまして。'), findsWidgets);
    expect(lib.prefs.getBool('romaji'), isFalse);
    lib.choose('zh1');
    await tester.pumpAndSettle();
    expect(find.text('Nǐ hǎo!'), findsWidgets);
  });

  testWidgets(
    'switching from Japanese to Spanish resets search and keeps saves',
    (tester) async {
      final lib = await launch(tester, width: 340);
      lib.choose('ja1');
      await tester.pumpAndSettle();
      await tap(tester, 'Explore');
      await tester.tap(find.byTooltip('Save').hitTestable().first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ken');
      await tester.pumpAndSettle();
      lib.choose('es1');
      await tester.pumpAndSettle();
      expect(find.text('Español or English'), findsOneWidget);
      expect(find.text('All levels'), findsOneWidget);
      expect(find.text('Hola, soy Vera.'), findsWidgets);
      expect(lib.saved, contains('ja1-01/s01'));
      expect(lib.showReading(lib.next), isFalse);
      await tester.enterText(find.byType(TextField), 'de donde eres');
      await tester.pumpAndSettle();
      expect(find.text('¿De dónde eres?'), findsWidgets);
      expect(find.text('ケンです。'), findsNothing);
    },
  );
}
