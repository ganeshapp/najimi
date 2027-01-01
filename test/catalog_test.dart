import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/model.dart';

void _requireText(RowData row, List<String> fields, String where) {
  for (final field in fields) {
    final value = row[field];
    if (value is! String || value.trim().isEmpty) {
      fail('$where needs a non-empty $field.');
    }
  }
}

void _checkCaptions(Lesson lesson) {
  final id = lesson.id;
  final chapters = {for (final c in lesson.chapters) c['id']: c};
  expect(chapters, hasLength(lesson.chapters.length), reason: id);
  final visits = <String>[];
  final firstUse = <String, int>{};
  final target = lesson.track.substring(0, 2);
  final pauses = RegExp(r'[\s,.!?，。！？、…]+');
  var previousEnd = 0;
  for (final cue in lesson.timeline) {
    final at = cue['startMs'] as int;
    final spoken = cue['speechEndMs'] as int;
    final end = cue['endMs'] as int;
    final where = '$id at $at ms';
    _requireText(cue, ['text', 'label', 'chapterId', 'role'], where);
    if (cue['lessonKey'] != id ||
        at < 0 ||
        at >= spoken ||
        spoken >= end ||
        (previousEnd != 0 && previousEnd != at)) {
      fail('$where has an invalid caption interval or lesson key.');
    }
    previousEnd = end;
    final chapter = cue['chapterId'] as String;
    final heading = chapters[chapter];
    if (heading == null || cue['label'] != heading['title']) {
      fail('$where names an unknown or incorrectly labelled chapter.');
    }
    if (visits.isEmpty || visits.last != chapter) {
      expect(heading['startMs'], at, reason: where);
      visits.add(chapter);
    }
    final role = cue['role'];
    final model = cue['language'] == target;
    if (cue['repeat'] != (role == 'repeat' || role == 'respond') ||
        cue['recall'] !=
            (role == 'repeat' || role == 'respond' || role == 'prompt')) {
      fail('$where has inconsistent response instructions.');
    }
    if (!model) {
      // An English listening prompt should leave the answer hidden.
      if (cue['language'] != 'en' ||
          !const {'guide', 'prompt'}.contains(role) ||
          cue['refId'] != '' ||
          cue['korean'] != '' ||
          cue['english'] != '' ||
          (cue['py'] ?? '') != '') {
        fail('$where is an invalid prompt or reveals its answer.');
      }
      continue;
    }
    final key = cue['refId'] as String;
    final ref = lesson.byId[key];
    if (ref == null || !const {'model', 'repeat', 'respond'}.contains(role)) {
      fail('$where has an invalid spoken example ($key).');
    }
    firstUse.putIfAbsent(key, () => at);
    // Spoken pauses sometimes add a comma to an otherwise identical card.
    if (cue['text'] != cue['korean'] ||
        cue['english'] != ref['en'] ||
        cue['py'] != ref['py'] ||
        (cue['text'] as String).replaceAll(pauses, '') !=
            (ref['ko'] as String).replaceAll(pauses, '')) {
      fail('$where disagrees with the text, translation or reading of $key.');
    }
  }
  expect(visits, orderedEquals(chapters.keys), reason: id);
  expect(previousEnd, lesson.durationMs, reason: id);
  for (final ref in lesson.references) {
    final key = ref['id'] as String;
    expect(firstUse[key], isNotNull, reason: '$id/$key');
    expect(ref['atMs'], firstUse[key], reason: '$id/$key');
  }
}

int _ordinal(Lesson lesson) => lesson.number + (level(lesson.track) - 1) * 30;

void main() {
  final lessons = decodeLessons(File('assets/course.json').readAsStringSync());
  final byId = {for (final lesson in lessons) lesson.id: lesson};

  test('each city has a consecutive series of half-hour lessons', () {
    expect(lessons, hasLength(330));
    expect(byId, hasLength(lessons.length));
    for (final track in tracks) {
      const count = 30;
      expect(
        lessons.where((l) => l.track == track).map((l) => l.id),
        orderedEquals(List.generate(count, (i) => lessonId(track, i + 1))),
      );
    }
    for (final lesson in lessons) {
      final id = lesson.id;
      expect(id, lessonId(lesson.track, lesson.number));
      expect(lesson.durationMs, 1800000, reason: id);
      expect(lesson.url, startsWith('https://github.com/ganeshapp/'));
      _requireText(lesson.json, ['title', 'outcome', 'patterns'], id);
    }
  });

  test('the same Mandarin phrase is findable in Hanzi, pinyin and English', () {
    final first = byId['zh1-01']!;
    final greeting = normalized(referenceText(first.byId['s02']!));
    for (final search in [
      '你好，我叫小张',
      'Nǐ hǎo, wǒ jiào Xiǎo Zhāng',
      'nihao wo jiao xiaozhang',
      'ni3 hao3 wo3 jiao4 xiao3 zhang1',
      'Hi, I’m Xiao Zhang',
    ]) {
      expect(containsQuery(greeting, search), isTrue, reason: search);
      expect(first.matches(search), isTrue, reason: search);
    }
    expect(first.matches('ni3 hui4 shuo1 zhong1 wen2 ma5'), isTrue);
    expect(first.matches('会议室'), isTrue);
    expect(first.matches('부산에 잘 도착했어요'), isFalse);
  });

  test('updated Mandarin recordings carry their original chapter clocks', () {
    final shanghai = lessons.where((l) => l.track == 'zh1');
    expect(shanghai, hasLength(30));
    for (final l in shanghai) {
      expect(l.revision, 2, reason: l.id);
      expect(l.url, endsWith('/${l.id}-r2.zip'));
      expect(
        l.previousChapterMs.keys,
        unorderedEquals(l.chapters.map((c) => c['id'])),
      );
      var last = -1;
      for (final c in l.chapters) {
        final time = l.previousChapterMs[c['id']]!;
        expect(time, greaterThan(last), reason: l.id);
        expect(time, lessThan(l.durationMs), reason: l.id);
        last = time;
      }
    }
  });

  test('pinyin keyboards can type ü without changing English v sounds', () {
    final green = normalized('绿色 Lǜsè green');
    for (final spelling in ['lü se', 'lv4 se4', 'lu:4se4']) {
      expect(containsQuery(green, spelling), isTrue, reason: spelling);
    }
    expect(containsQuery(normalized('女儿 nǚ’ér'), 'nv3 er2'), isTrue);
    expect(containsQuery(normalized('arrive'), 'arriue'), isFalse);
  });

  test(
    'Korean search ignores phrase spacing, punctuation and English case',
    () {
      final seoul = byId['v3-02']!;
      expect(seoul.matches('한국어 하세요?'), isTrue);
      expect(seoul.matches('인도에서왔어요'), isTrue);
      expect(seoul.matches('DO YOU SPEAK KOREAN'), isTrue);
      expect(seoul.matches('你好'), isFalse);
      final busan = byId['ko2-01']!;
      expect(busan.matches('부산에 잘도착했어요'), isTrue);
      expect(busan.matches('have you unpacked'), isTrue);
    },
  );

  test('cards include translations, pinyin, rōmaji and linked word help', () {
    for (final lesson in lessons) {
      final refs = lesson.byId;
      expect(refs, hasLength(lesson.references.length), reason: lesson.id);
      expect(refs.values.map((r) => r['kind']).toSet(), {'sentence', 'word'});
      for (final ref in lesson.references) {
        final key = ref['id'] as String;
        final where = '${lesson.id}/$key';
        _requireText(ref, [
          'id',
          'ko',
          'en',
          'audio',
          if (readingHelp(lesson.track) != null) 'py',
        ], where);
        expect(ref['audio'], 'reference/$key.m4a', reason: where);
        if (lesson.url.isNotEmpty) {
          expect(lesson.files, contains(ref['audio']), reason: where);
        }
        for (final part in ref['parts'] as List) {
          expect(refs[part]?['kind'], 'word', reason: where);
          expect(refs[part]?['parent'], key, reason: where);
        }
        final parent = ref['parent'];
        if (parent != null) {
          expect(refs[parent]?['kind'], 'sentence', reason: where);
          expect(refs[parent]?['parts'], contains(key), reason: where);
        }
      }
    }
  });

  test('grammar examples open sentences from the same lesson', () {
    for (final lesson in lessons) {
      expect(lesson.grammar, isNotEmpty, reason: lesson.id);
      final ids = <String>{};
      for (final note in lesson.grammar) {
        _requireText(note, [
          'id',
          'title',
          'pattern',
          'explanation',
        ], lesson.id);
        expect(ids.add(note['id'] as String), isTrue, reason: lesson.id);
        final examples = note['examples'] as List;
        expect(examples, isNotEmpty, reason: lesson.id);
        for (final example in examples) {
          expect(lesson.byId[example]?['kind'], 'sentence', reason: lesson.id);
        }
      }
    }
  });

  test(
    'exercises resolve all examples and have one unambiguous correct reply',
    () {
      final ids = <String>{};
      for (final lesson in lessons) {
        final items = lesson.practice;
        expect(
          items.where((q) => q['kind'] == 'change'),
          hasLength(2),
          reason: lesson.id,
        );
        expect(
          items.where((q) => q['kind'] == 'reply'),
          hasLength(2),
          reason: lesson.id,
        );
        for (final q in items) {
          final id = q['id'] as String;
          expect(ids.add(id), isTrue, reason: id);
          _requireText(q, ['id', 'title', 'prompt', 'explanation'], id);
          for (final key in [
            'sourceRefId',
            'answerRefId',
            if (q.containsKey('baseRefId')) 'baseRefId',
          ]) {
            expect(
              lesson.byId[q[key]]?['kind'],
              'sentence',
              reason: '$id/$key',
            );
          }
          final hints = maps(q['hints']);
          expect(hints, isNotEmpty, reason: id);
          for (final hint in hints) {
            _requireText(hint, ['label', 'text'], id);
          }
          if (q['kind'] == 'change') continue;
          expect(q['kind'], 'reply', reason: id);
          final choices = maps(q['choices']);
          expect(choices, hasLength(3), reason: id);
          expect(choices.map((a) => a['id']).toSet(), hasLength(3), reason: id);
          expect(
            choices.map((a) => a['text']).toSet(),
            hasLength(3),
            reason: id,
          );
          expect(
            choices.where((a) => a['correct'] == true),
            hasLength(1),
            reason: id,
          );
          for (final choice in choices) {
            _requireText(choice, ['id', 'text', 'feedback'], id);
            expect(choice['correct'], isA<bool>(), reason: id);
          }
        }
      }
    },
  );

  test(
    'chapter headings, transcripts and card timestamps follow the audio',
    () {
      for (final lesson in lessons) {
        _checkCaptions(lesson);
      }
    },
  );

  test(
    'spaced review brings back actual earlier lines within each language',
    () {
      final seen = <String>{};
      for (final lesson in lessons) {
        final id = lesson.id;
        final sources = <String>{};
        final intervals = <int>{};
        for (final ref in lesson.references) {
          final review = ref['reviewLesson'];
          if (review == null) continue;
          // Seoul stores its original review numbers. The new courses use IDs.
          final sourceId =
              review is int ? lessonId('ko1', review) : review as String;
          final prior = byId[sourceId];
          if (prior == null ||
              !seen.contains(sourceId) ||
              prior.code != lesson.code) {
            fail('$id references an unavailable earlier lesson ($sourceId).');
          }
          sources.add(sourceId);
          final lag = _ordinal(lesson) - _ordinal(prior);
          expect(lag, isPositive, reason: id);
          // Bridge lines reuse an idea in a new setting. The recall lines are
          // deliberately verbatim so they exercise recognition and retrieval.
          if (!(ref['id'] as String).startsWith('back-')) continue;
          intervals.add(lag);
          expect(
            prior.references.any((r) => r['ko'] == ref['ko']),
            isTrue,
            reason: '$id should recall a sentence from $sourceId',
          );
        }
        expect(lesson.previous, unorderedEquals(sources), reason: id);
        final expected = [
          1,
          3,
          7,
          14,
          25,
        ].where((lag) => lag < _ordinal(lesson));
        expect(intervals, containsAll(expected), reason: id);
        seen.add(id);
      }
    },
  );

  test(
    'new courses preserve the voices, chapter structure and reusable phrases',
    () {
      for (final l in lessons.where(
        (l) =>
            (level(l.track) >= 2 && l.track != 'ko2') ||
            ['es1', 'ja1'].contains(l.track),
      )) {
        final where = l.id;
        final tag =
            l.code == 'ko'
                ? 'korean-3-5-v1'
                : level(l.track) == 2
                ? 'tokyo-shanghai-madrid-2-v1'
                : 'spanish-japanese-1-v1';
        expect(
          l.url,
          'https://github.com/ganeshapp/najimi-assets/releases/download/$tag/$where-r1.zip',
        );
        expect(l.grammar, hasLength(3));
        expect(
          l.references.where((r) => (r['id'] as String).contains('-part-')),
          hasLength(4),
        );
        for (final scene in l.grammar) {
          final lines =
              (scene['examples'] as List).map((id) => l.byId[id]!).toList();
          expect(lines, hasLength(6));
          final speakers = lines.map((r) => r['speaker']).toSet();
          expect(speakers, hasLength(2), reason: where);
          for (final (i, line) in lines.indexed) {
            expect(line['speaker'], lines[i % 2]['speaker']);
            final word = l.byId[(line['parts'] as List).first]!;
            expect(
              line['ko'],
              contains(word['ko']),
              reason: '$where ${line["id"]}',
            );
          }
        }
        if (l.number == 1 && level(l.track) > 1) {
          expect(
            l.previous,
            contains(lessonId('${l.code}${level(l.track) - 1}', 30)),
          );
        }
      }
    },
  );

  test('the next course stays within the same language', () {
    for (final track in tracks) {
      final lesson = byId[lessonId(track, 30)]!;
      expect(
        lesson.nextLevel,
        <String, String>{
          'zh1': 'zh2',
          'ja1': 'ja2',
          'es1': 'es2',
          'ko1': 'ko2',
          'ko2': 'ko3',
          'ko3': 'ko4',
          'ko4': 'ko5',
        }[track],
      );
    }
  });

  test('Madrid searches accept unaccented text and Spanish punctuation', () {
    final lesson = byId['es1-01']!;
    for (final q in [
      '¿De dónde eres?',
      'de donde eres',
      'hablas espanol',
      '¿HABLAS INGLÉS?',
      'más despacio',
    ]) {
      expect(lesson.matches(q), isTrue, reason: q);
    }
    expect(lesson.readingKey, isNull);
    expect(lesson.matches('Konnichiwa'), isFalse);
  });

  test('Tokyo searches accept either kana script and keyboard romaji', () {
    final first = byId['ja1-01']!;
    expect(first.readingKey, 'romaji');
    for (final q in [
      'こんにちは',
      'まやです',
      'マヤです',
      'konnichiwa',
      'hajimemashite',
      'sō desu',
      'sou desu',
    ]) {
      expect(first.matches(q), isTrue, reason: q);
    }
    final station = byId['ja1-03']!;
    for (final q in ['高円寺駅', 'Kōenji-eki', 'Koenji eki', 'Kouenji eki']) {
      expect(station.matches(q), isTrue, reason: q);
    }
    expect(first.matches('me llamo'), isFalse);
  });
}
