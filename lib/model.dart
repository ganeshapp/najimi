import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef RowData = Map<String, dynamic>;
const tracks = ['zh1', 'ko1', 'ko2'];
String language(String track) => track == 'zh1' ? 'Mandarin' : 'Korean';
String location(String track) => switch (track) {
  'zh1' => 'Shanghai',
  'ko1' => 'Seoul',
  _ => 'Busan',
};
String levelName(String track) =>
    '${language(track)} · Level ${track.endsWith("2") ? 2 : 1}';
String lessonId(String track, int number) =>
    '${track == 'ko1' ? 'v3' : track}-${number.toString().padLeft(2, '0')}';
List<RowData> maps(dynamic values) => (values as List? ?? []).cast<RowData>();

class Lesson {
  final RowData json;
  Lesson(this.json);

  String get id => json['id'];
  String get title => json['title'];
  String get track => json['track'];
  bool get chinese => track == 'zh1';
  int get number => json['number'];
  String get outcome => json['outcome'];
  String get url => json['url'];
  String get sha256 => json['sha256'];
  int get downloadBytes => json['downloadBytes'];
  int get installedBytes => json['installedBytes'];
  int get durationMs => json['durationMs'];
  int get revision => json['revision'];
  late final Map<String, int> files = Map<String, int>.from(json['files']);
  late final List<RowData> chapters = maps(json['chapters']);
  late final List<RowData> timeline = maps(json['timeline']);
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
  bool matches(String s) => containsQuery(searchable, s);
}

String referenceText(RowData r) =>
    '${r["ko"]} ${r["py"] ?? ""} ${r["en"]} ${r["note"] ?? ""}';

String normalized(String s) {
  const vowels = ['āáǎà', 'ēéěè', 'īíǐì', 'ōóǒò', 'ūúǔù', 'üǖǘǚǜ'];
  var v = s.toLowerCase().replaceAll('u:', 'ü');
  for (var i = 0; i < vowels.length; i++) {
    v = v.replaceAll(RegExp('[${vowels[i]}]'), 'aeiouu'[i]);
  }
  return v.replaceAll(RegExp(r'[\s.,!?，。！？、’“”·\x27\-]+'), '');
}

bool containsQuery(String value, String query) {
  if (query.trim().isEmpty) return true;
  final q = normalized(query);
  if (value.contains(q)) return true;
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
