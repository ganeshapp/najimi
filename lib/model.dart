import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef RowData = Map<String, dynamic>;
const tracks = [
  'zh1',
  'zh2',
  'es1',
  'es2',
  'ja1',
  'ja2',
  'ko1',
  'ko2',
  'ko3',
  'ko4',
  'ko5',
];
String languageCode(String track) => track.substring(0, 2);
String? nextTrack(String track) {
  final candidate = '${languageCode(track)}${level(track) + 1}';
  return tracks.contains(candidate) ? candidate : null;
}

(String, String)? readingHelp(String track) => switch (languageCode(track)) {
  'zh' => ('pinyin', 'Pinyin'),
  'ja' => ('romaji', 'Rōmaji'),
  _ => null,
};
int level(String t) => int.parse(t.substring(2));
String storyName(String t) => switch (t) {
  'zh1' => 'The usual place',
  'es1' => 'The green bench',
  'ja1' => 'One corner, two views',
  'zh2' => 'A map of our own',
  'es2' => 'Radio Delicias',
  'ja2' => 'Room at the table',
  'ko1' => 'First encounters',
  'ko2' => 'A new home',
  'ko3' => 'Neighbourhood life',
  'ko4' => 'The guesthouse',
  'ko5' => 'Back among friends',
  _ => throw ArgumentError.value(t),
};
String language(String track) => switch (languageCode(track)) {
  'zh' => 'Mandarin',
  'es' => 'Spanish',
  'ja' => 'Japanese',
  'ko' => 'Korean',
  _ => throw ArgumentError.value(track),
};
String location(String track) => switch (track) {
  'zh1' || 'zh2' => 'Shanghai',
  'es1' || 'es2' => 'Madrid',
  'ja1' || 'ja2' => 'Tokyo',
  'ko1' || 'ko5' => 'Seoul',
  'ko2' || 'ko3' => 'Busan',
  'ko4' => 'Jeonju',
  _ => throw ArgumentError.value(track),
};
String levelName(String track) => '${language(track)} · Level ${level(track)}';
String lessonId(String track, int number) =>
    '${track == 'ko1' ? 'v3' : track}-${number.toString().padLeft(2, '0')}';
List<RowData> maps(dynamic values) => (values as List? ?? []).cast<RowData>();

class Lesson {
  final RowData json;
  Lesson(this.json);

  String get id => json['id'];
  String get title => json['title'];
  String get track => json['track'];
  String get code => languageCode(track);
  String? get readingKey => readingHelp(track)?.$1;
  String? get nextLevel => nextTrack(track);
  int get number => json['number'];
  String get outcome => json['outcome'];
  String get url => json['url'];
  String get sha256 => json['sha256'];
  int get downloadBytes => json['downloadBytes'];
  int get installedBytes => json['installedBytes'];
  int get durationMs => json['durationMs'];
  int get revision => json['revision'];
  // Only editions with the same chapters and stable lesson/reference IDs
  // opt in to carrying progress forward from the preceding recording.
  late final Map<String, int> previousChapterMs = Map<String, int>.from(
    json['previousChapterMs'] ?? const {},
  );
  late final Map<String, int> files = Map<String, int>.from(json['files']);
  late final List<RowData> chapters = maps(json['chapters']);
  late final List<RowData> timeline = _expandCues();
  List<RowData> _expandCues() {
    // Only materialise the current lesson's transcript when first opened.
    final cues = jsonDecode(json['cues'] as String) as List;
    var chapter = 0;
    return List<RowData>.generate(cues.length, (i) {
      final cue = cues[i] as List;
      final start = cue[0] as int;
      while (chapter + 1 < chapters.length &&
          chapters[chapter + 1]['startMs'] <= start) {
        chapter++;
      }
      final ch = chapters[chapter];
      final role = cue[2] as String;
      final isReply = role == 'repeat' || role == 'respond';
      final ref = byId[cue[3]];
      final text = cue[4] == '' ? ref!['ko'] : cue[4];
      return {
        'startMs': start,
        'speechEndMs': cue[1],
        'endMs': i + 1 < cues.length ? cues[i + 1][0] : durationMs,
        'label': ch['title'],
        'chapterId': ch['id'],
        'lessonKey': id,
        'role': role,
        'refId': cue[3],
        'text': text,
        'repeat': isReply,
        'recall': isReply || role == 'prompt',
        'language': ref == null ? 'en' : code,
        'korean': ref == null ? '' : text,
        'english': ref?['en'] ?? '',
        if (track != 'ko1') 'py': ref?['py'] ?? '',
      };
    }, growable: false);
  }

  late final List<RowData> references = maps(json['references']);
  late final List<RowData> grammar = maps(json['grammar']);
  late final List<RowData> practice = maps(json['practice']);
  late final List<String> previous = List<String>.from(json['previous'] ?? []);
  late final Map<String, RowData> byId = {
    for (final r in references) r['id'] as String: r,
  };
  late final String searchable = normalized(
    '$title $outcome ${references.map(referenceText).join(" ")} ${grammar.map((g) => g["pattern"]).join(" ")}',
  );
  bool matches(String s) =>
      containsQuery(searchable, s, japanese: code == 'ja');
}

String referenceText(RowData r) =>
    '${r["ko"]} ${r["py"] ?? ""} ${r["en"]} ${r["note"] ?? ""}';

String normalized(String s) {
  const vowels = ['āáǎà', 'ēéěè', 'īíǐì', 'ōóǒò', 'ūúǔù', 'üǖǘǚǜ'];
  var v = s.toLowerCase().replaceAll('u:', 'ü');
  for (var i = 0; i < vowels.length; i++) {
    v = v.replaceAll(RegExp('[${vowels[i]}]'), 'aeiouu'[i]);
  }
  // Make a Spanish line findable without a Spanish keyboard. Treat the
  // two kana syllabaries alike for Japanese words such as マヤ and まや.
  return v
      .replaceAll('ñ', 'n')
      .replaceAllMapped(
        RegExp('[ァ-ヶ]'),
        (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x60),
      )
      .replaceAll(RegExp(r'[\s.,!?¡¿，。！？、’“”「」·・\x27\-\u0300-\u0308]+'), '');
}

// Japanese keyboards often spell a long vowel with two letters, while
// the reading on screen uses a macron. Match either form without changing
// the displayed spelling.
String japaneseQuery(String v) {
  return v
      .replaceAll('ou', 'o')
      .replaceAll('oo', 'o')
      .replaceAll('uu', 'u')
      .replaceAll('aa', 'a')
      .replaceAll('ee', 'e');
}

bool containsQuery(String value, String query, {bool japanese = false}) {
  if (query.trim().isEmpty) return true;
  final q = normalized(query);
  if (value.contains(q)) return true;
  if (japanese && japaneseQuery(value).contains(japaneseQuery(q))) return true;
  final unnumbered = q.replaceAll(RegExp(r'(?<=[a-z])[1-5]'), '');
  if (unnumbered.isEmpty) return false;
  if (unnumbered != q && value.contains(unnumbered)) return true;
  // Standard pinyin keyboard spelling of ü after l and n.
  return unnumbered.contains(RegExp('[ln]v')) &&
      value.contains(unnumbered.replaceAll('lv', 'lu').replaceAll('nv', 'nu'));
}

List<Lesson> decodeLessons(String data) {
  final source = jsonDecode(data) as List;
  return source.map((row) => Lesson(row as RowData)).toList(growable: false);
}

Future<List<Lesson>> readLessons() async => compute(
  decodeLessons,
  await rootBundle.loadString('assets/course.json', cache: false),
);
