import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/main.dart';
import 'package:najimi/model.dart';
import 'package:najimi/player.dart';
import 'package:najimi/picture_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Keep file I/O out of the widget test's simulated clock.
class _OfflineLibrary extends Library {
  _OfflineLibrary(super.all, super.prefs, super.player);
  final cache = <String, Future<PictureBook>>{};
  @override
  Future<PictureBook> pictures(String code) => cache.putIfAbsent(
    code,
    () => Future.value(
      PictureBook.parse(
        code,
        PictureBook.indices(code)
            .map(
              (s) => File('course/pictures/$s.txt').readAsStringSync().trim(),
            )
            .join('\n'),
        File('course/pictures/$code.txt').readAsStringSync(),
      )..addPatterns(
        File('course/pictures/frames-$code.txt').readAsStringSync(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lessons = decodeLessons(File('assets/course.json').readAsStringSync());

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
    await tester.pumpAndSettle();
  }

  Future<Library> launch(
    WidgetTester tester,
    String track, {
    double width = 390,
    Map<String, Object> prefs = const {},
  }) async {
    tester.view.physicalSize = Size(width, 814);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'track': track, ...prefs});
    final lib = _OfflineLibrary(
      lessons,
      await SharedPreferences.getInstance(),
      Player(),
    );
    await tester.pumpWidget(Najimi(library: lib));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Explore'));
    await tap(tester, find.text('Pictures'));
    return lib;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  testWidgets('scene to card, swipe, save, find in You and remove', (
    tester,
  ) async {
    final lib = await launch(
      tester,
      'ko2',
      prefs: {
        'saved': ['ko2-01/s01'],
      },
    );
    expect(find.textContaining('1,000 words'), findsOneWidget);
    await tap(tester, find.text('Food & drink'));
    await tap(tester, find.text('Browse'));
    await tap(tester, find.text('At the café').last);
    await tap(tester, find.bySemanticsLabel('Americano'));
    expect(find.text('아메리카노'), findsWidgets);
    await tap(tester, find.text('아메리카노'));
    await tap(tester, find.byTooltip('Save picture'));
    expect(
      lib.prefs.getStringList('saved'),
      contains('picture/ko/cafe/Americano'),
    );
    await tester.fling(
      find.byType(PageView).hitTestable().first,
      const Offset(-350, 0),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.text('croissant'), findsWidgets);
    await back(tester);
    await back(tester);
    await tap(tester, find.text('You'));
    await tap(tester, find.text('Saved pictures'));
    expect(find.text('Americano'), findsOneWidget);
    await tap(tester, find.text('Americano'));
    await tap(tester, find.byTooltip('Remove saved picture'));
    await back(tester);
    expect(find.text('No saved pictures yet'), findsOneWidget);
    expect(lib.saved, {'ko2-01/s01'});
  });
  testWidgets('search pinyin, hide and uncover pictures, keep progress', (
    tester,
  ) async {
    final lib = await launch(tester, 'zh1', width: 320);
    await tester.enterText(find.byType(TextField), 'lv4cha2');
    await tester.pumpAndSettle();
    expect(find.text('绿茶'), findsOneWidget);
    await tap(tester, find.byTooltip('Hide labels'));
    expect(find.text('绿茶'), findsNothing);
    await tap(tester, find.byType(PictureArt));
    expect(find.text('green tea'), findsOneWidget);
    await back(tester);
    expect(lib.seenPictures, contains('picture/zh/cafe/green tea'));
    await tap(tester, find.byTooltip('Clear'));
    await tap(tester, find.text('A taste of Shanghai'));
    await tap(tester, find.byType(PictureArt));
    await tap(tester, find.byTooltip('Next picture'));
    expect(find.text('Show word'), findsOneWidget);
    await tap(tester, find.text('Show word'));
    expect(find.text('pan-fried buns'), findsOneWidget);
  });
  testWidgets('a missed match can be retried and feeds review', (tester) async {
    final lib = await launch(tester, 'es1', width: 355);
    await tester.enterText(find.byType(TextField), 'churros');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Find it'));
    Finder option(bool right) => find.byWidgetPredicate(
      (w) => w is PictureArt && (w.word.english == 'churros') == right,
    );
    await tap(tester, option(false));
    await tap(tester, find.text('Finish'));
    expect(lib.recall['picture/es/local-es/churros']['level'], 0);
    await tap(tester, find.text('Try 1 again'));
    await tap(tester, option(true));
    await tap(tester, find.text('Finish'));
    expect(find.text('All matched!'), findsOneWidget);
    expect(lib.recall['picture/es/local-es/churros']['level'], 1);
    expect(lib.passed, isEmpty);
  });
  testWidgets(
    'swap the word changes the Korean particle and keeps the picture saved',
    (tester) async {
      final lib = await launch(tester, 'ko1', width: 340);
      await tap(tester, find.text('Browse'));
      await tap(tester, find.text('Health').last);
      await tap(tester, find.text('Your body').last);
      await tap(tester, find.text('Swap the word'));
      expect(find.text('My right shoulder hurts.'), findsOneWidget);
      await tap(tester, find.bySemanticsLabel('hand').last);
      expect(find.text('My right hand hurts.'), findsOneWidget);
      expect(find.text('오른쪽 손이 아파요.', findRichText: true), findsWidgets);
      await tap(tester, find.byTooltip('Save picture').last);
      expect(
        lib.prefs.getStringList('saved'),
        contains('picture/ko/body/hand'),
      );
      await tap(tester, find.byTooltip('Close').last);
      await back(tester);
      lib.choose('ja1');
      await tester.pumpAndSettle();
      expect(find.textContaining('296 words'), findsOneWidget);
      expect(find.text('Tokyo favourites'), findsWidgets);
      expect(find.text('Saved pictures · 1'), findsNothing);
    },
  );

  testWidgets(
    'Korean directory, search shortcut and new scenes work across levels',
    (tester) async {
      final lib = await launch(tester, 'ko5', width: 340);
      expect(find.textContaining('63 topics'), findsOneWidget);
      await tap(tester, find.text('On the subway'));
      await tap(tester, find.bySemanticsLabel('transit card'));
      expect(find.text('교통카드'), findsWidgets);
      await tap(tester, find.text('교통카드'));
      await tap(tester, find.byTooltip('Save picture'));
      await back(tester);
      await back(tester);
      lib.choose('ko3');
      await tester.pumpAndSettle();
      expect(find.text('Saved pictures · 1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ㄱㅌㅋㄷ');
      await tester.pumpAndSettle();
      expect(find.text('교통카드'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'subway');
      await tester.pumpAndSettle();
      await tap(tester, find.byType(ActionChip));
      expect(find.text('지하철에서'), findsOneWidget);
      await back(tester);
      await tap(tester, find.byTooltip('Clear'));
      for (final (group, title) in [
        ('At home', 'Moving in'),
        ('Food & drink', 'Eating out'),
        ('Food & drink', 'Street food & treats'),
        ('Leisure', 'By the sea'),
        ('Leisure', 'A mountain weekend'),
      ]) {
        await tap(tester, find.text('Browse'));
        await tap(tester, find.text(group).last);
        await tap(tester, find.text(title).last);
        expect(find.text('Tap a dot to learn the word'), findsOneWidget);
        await back(tester);
      }
      await tap(tester, find.text('Browse'));
      await tap(tester, find.text('Daily actions').last);
      expect(find.text('Describing things').hitTestable(), findsOneWidget);
      await tap(tester, find.text('Everyday actions').last);
      await tap(tester, find.text('Swap the word'));
      expect(find.byTooltip('Close'), findsWidgets);
    },
  );

  testWidgets('all eight scenes connect to real words on a compact device', (
    tester,
  ) async {
    await launch(tester, 'ja1', width: 360);
    for (final title in [
      'At the café',
      'Your body',
      'Fruit stall',
      'In the kitchen',
      'Around the house',
      'On the street',
      'At my desk',
      'In the park',
    ]) {
      await tester.scrollUntilVisible(
        find.text(title).last,
        250,
        scrollable:
            find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .last,
      );
      await tap(tester, find.text(title).last);
      expect(find.text('Tap a dot to learn the word'), findsOneWidget);
      await back(tester);
    }
  });
}
