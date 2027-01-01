import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/model.dart';
import 'package:najimi/picture_book.dart';

String _read(String name) =>
    File('course/pictures/$name.txt').readAsStringSync();

void main() {
  String indexFor(String code) =>
      PictureBook.indices(code).map((f) => _read(f).trim()).join('\n');
  final index = indexFor('ja');
  final books = {
    for (final code in tracks.map(languageCode).toSet())
      code: PictureBook.parse(code, indexFor(code), _read(code))
        ..addPatterns(_read('frames-$code')),
  };
  final ko = books['ko']!;
  final ja = books['ja']!;
  final zh = books['zh']!;
  final es = books['es']!;

  test('each course has its language book and only its own local menu', () {
    expect(books.keys, unorderedEquals(['ko', 'ja', 'es', 'zh']));
    final subjects = <String, List<String>>{};
    for (final line in indexFor('ko').split('\n')) {
      final row = line.trim().split('|');
      expect(row, hasLength(4), reason: line);
      expect(subjects.containsKey(row.first), isFalse, reason: row.first);
      subjects[row.first] = row.last.split(',');
    }
    final keys = <String>{};
    for (final book in books.values) {
      final code = book.code;
      final local = 'local-$code';
      final expected = subjects.keys.where(
        (id) =>
            (!id.startsWith('local-') || id == local) &&
            (code == 'ko' || !id.startsWith('k-')),
      );
      expect(book.topics.map((t) => t.id), unorderedEquals(expected));
      expect(book.topics[1].id, local);
      expect(book.all, hasLength(code == 'ko' ? 1000 : 296), reason: code);
      expect(book.topics, hasLength(code == 'ko' ? 63 : 19));
      expect(
        book.all.map((w) => w.english).toSet(),
        hasLength(book.all.length),
      );
      for (final t in book.topics) {
        expect(t.code, code);
        expect([
          t.title,
          t.localTitle,
          t.section,
          t.tip,
        ], everyElement(isNotEmpty));
        expect(t.words.map((w) => w.english), orderedEquals(subjects[t.id]!));
        for (final w in t.words) {
          expect(keys.add(w.key), isTrue, reason: w.key);
          expect(w.key, 'picture/$code/${t.id}/${w.english}');
          expect([w.word, w.example, w.translation], everyElement(isNotEmpty));
          expect(w.reading.isNotEmpty, code != 'es', reason: w.key);
          expect(w.kana.isNotEmpty, code == 'ja', reason: w.key);
          expect(
            w.pronunciation.isNotEmpty,
            code == 'zh' || code == 'ja',
            reason: w.key,
          );
        }
      }
    }
    expect(ko.topics[1].words.first.word, '김밥');
    expect(zh.topics[1].words.first.word, '小笼包');
    expect(ja.topics[1].words.first.word, 'おにぎり');
    expect(es.topics[1].words.first.english, 'potato omelette');
  });

  test(
    'picture swaps use complete sentences with the right topic and reading',
    () {
      for (final book in books.values) {
        final withReadings = ['ja', 'zh'].contains(book.code);
        for (final t in book.topics) {
          final pattern = t.pattern!;
          expect(pattern.options, hasLength(5));
          for (final pair in pattern.options.entries) {
            expect(pair.key.topic, t);
            expect(pair.value.reading.isNotEmpty, withReadings);
            expect(pair.value.english, isNotEmpty);
            expect(pair.value.text, isNotEmpty);
          }
        }
      }
    },
  );

  test('each headword addresses the intended cell in a real WebP sheet', () {
    final seen = <String>{};
    for (final book in books.values) {
      final (menu, start) = switch (book.code) {
        'ko' => ('local1', 0),
        'zh' => ('local1', 8),
        'ja' => ('local2', 0),
        'es' => ('local2', 8),
        _ => throw StateError(book.code),
      };
      for (final t in book.topics) {
        final local = t.id.startsWith('local-');
        expect(t.artwork, local ? menu : t.id);
        expect(t.words, hasLength(local ? 8 : 16));
        for (final (i, w) in t.words.indexed) {
          expect(w.cell, local ? i + start : i, reason: w.key);
        }
        if (!seen.add(t.artwork)) continue;
        final path = 'assets/pictures/${t.artwork}.webp';
        final bytes = File(path).readAsBytesSync();
        expect(String.fromCharCodes(bytes, 0, 4), 'RIFF', reason: path);
        expect(String.fromCharCodes(bytes, 8, 12), 'WEBP', reason: path);
      }
    }
  });

  test(
    'Korean extensions add 704 illustrated meanings without duplicating earlier entries',
    () {
      final older = ko.all.where((w) => !w.topic.id.startsWith('k-')).toList();
      expect(older, hasLength(296));
      final forms = older.map((w) => w.word).toSet();
      final sentences = <String>{};
      for (final t in ko.topics.where((t) => t.id.startsWith('k-'))) {
        for (final w in t.words) {
          expect(forms.add(w.word), isTrue, reason: w.key);
          expect(w.example, contains(w.word), reason: w.key);
          expect(sentences.add(w.example), isTrue, reason: w.key);
        }
        for (final entry in t.pattern!.options.entries) {
          expect(
            entry.value.text,
            contains(entry.key.word),
            reason: entry.key.key,
          );
        }
      }
      expect(sentences, hasLength(704));
      expect(ko.topics.map((t) => t.section).toSet(), hasLength(10));
    },
  );

  test('invalid headers, missing topics and missing readings are rejected', () {
    final text = _read('ja');
    final duplicate = '${index.trim()}\n${index.split('\n').first}';
    expect(
      () => PictureBook.parse('ja', duplicate, text),
      throwsFormatException,
    );
    for (final invalid in [
      text.replaceFirst('#body', '#cafe'),
      text.replaceFirst('#body', '#unknown'),
      text.replaceFirst(RegExp(r'^#cafe[^\n]*'), '#cafe|カフェで'),
      text.substring(text.indexOf('#body')),
      text.replaceFirst('|あめりかーの', '|'),
      text.replaceFirst(RegExp(r'\nアメリカーノ[^\n]*'), ''),
    ]) {
      expect(
        () => PictureBook.parse('ja', index, invalid),
        throwsFormatException,
      );
    }
  });

  test('readings match real keyboard input across writing systems', () {
    void first(PictureBook book, String meaning, List<String> queries) {
      for (final query in queries) {
        expect(book.search(query, null).first.english, meaning, reason: query);
      }
    }

    first(ja, 'fridge', [
      '冷蔵庫',
      'れいぞうこ',
      'レイゾウコ',
      'reizōko',
      'reizoko',
      'reizouko',
    ]);
    first(ja, 'rice ball', ['onigiri', 'オニギリ']);
    first(zh, 'green tea', ['绿茶', 'lǜ chá', 'lv4 cha2', 'lu:4cha2']);
    first(zh, 'soup dumplings', ['小笼包', 'xiao3 long2 bao1']);
    first(ko, 'strawberry milkshake', [
      '딸기셰이크',
      '딸기 쉐이크',
      'ttalgi syeikeu',
      'strawberry shake',
    ]);
    first(ko, 'gimbap', ['김밥', 'kimbap']);
    first(ko, 'subway station', [
      '지하철역',
      'ㅈㅎㅊㅇ',
      'jihacheollyeok',
      'metro station',
    ]);
    first(ko, 'transit card', ['교통 카드', 'T-money', 'ㄱㅌㅋㄷ']);
    first(ko, 'digital door lock', ['도어락', '도어록']);
    first(ko, 'nosebleed', ['코피', 'nosebleed']);
    first(ko, 'power bank', ['보조배터리', 'ㅂㅈㅂㅌㄹ']);
    expect(
      ko.search('분리수거', null),
      containsAll(ko.topics.singleWhere((t) => t.id == 'k-recycle').words),
    );
    expect(ko.search('ㅈㅎㅊㅇ', {'picture/ko/cafe/Americano'}), isEmpty);
    for (final book in [es, ja, zh]) {
      expect(book.search('T-money', null), isEmpty);
    }
    first(es, 'sandwich', ['el sándwich', 'SANDWICH']);
    first(es, 'tissues', ['panuelos', 'los pañuelos']);
    first(es, 'potato omelette', ['omelet']);
    for (final book in [es, ja, zh]) {
      expect(book.search('딸기 쉐이크', null), isEmpty);
    }
  });

  test('direct matches precede partial matches and topic suggestions', () {
    final coffee = ko.search('coffee', null);
    expect(coffee.first.english, 'Americano');
    expect(coffee[1].english, 'iced coffee');
    expect(coffee, containsAll(ko.topics.first.words));
    final tea = ko.search('tea', null).map((w) => w.english);
    expect(tea.first, 'green tea');
    expect(ko.search('우리 몸', null), hasLength(16));
    expect(ja.search('anatomy', null), hasLength(16));
    expect(zh.search('eggplant', null).first.english, 'aubergine');
    expect(
      es.search('zebra crossing', null).first.english,
      'pedestrian crossing',
    );
    expect(ko.search('unknown123xyz', null), isEmpty);
  });

  test('saved searches keep meanings separate across topics and courses', () {
    final matches = ko.search('배', null).where((w) => w.word == '배');
    expect(
      matches.map((w) => w.english),
      unorderedEquals(['pear', 'belly', 'boat']),
    );
    final pear = matches.singleWhere((w) => w.english == 'pear');
    final saved = {pear.key, ja.all.first.key, 'v3-01/s01'};
    expect(ko.search('', saved), [pear]);
    expect(ko.search('배', saved), [pear]);
    expect(ko.search('belly', saved), isEmpty);
    expect(ja.search('', saved), [ja.all.first]);
    expect(zh.search('', saved), isEmpty);
    expect(ko.search('', <String>{}), isEmpty);
    expect(ko.search(' ', null), orderedEquals(ko.all));
  });

  test(
    'choices include the target once and exclude homonyms and duplicates',
    () {
      final same = ko.all.where((w) => w.word == '배').toList();
      final target = same.last;
      final pool = [
        ...same,
        ...ko.topics.first.words,
        ...ko.topics.first.words,
      ];
      final choices = pictureChoices(target, pool, random: Random(17));
      expect(choices, hasLength(4));
      expect(choices.map((w) => w.word).toSet(), hasLength(4));
      expect(choices.where((w) => w.word == target.word), [target]);
      expect(pictureChoices(target, same), [target]);
    },
  );

  test(
    'rounds surface misses, new cards and earlier reviews in that order',
    () {
      final words = ko.topics.first.words;
      final before = words.toList();
      final recall = {
        for (final (i, w) in words.indexed)
          if (i != 9) w.key: {'level': i == 13 ? 0 : 1, 'due': 1000 + i},
      };
      final round = pictureRound(words, recall, random: Random(42));
      expect(round, [before[13], before[9], ...before.take(6)]);
      expect(words, orderedEquals(before));
      expect(pictureRound([words.first], recall), [words.first]);
      expect(pictureRound([], recall), isEmpty);
    },
  );
}
