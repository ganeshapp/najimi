import 'dart:math';
import 'package:flutter/services.dart';
import 'model.dart';

/// Headwords and examples stay independent of lesson downloads and revisions.
/// All five Korean courses share the same book.
class PictureBook {
  final String code;
  final List<PictureTopic> topics;
  PictureBook(this.code, this.topics);

  static Future<PictureBook> load(String code) async {
    final texts = await Future.wait([
      for (final file in ['subjects', code, 'frames-$code'])
        rootBundle.loadString('course/pictures/$file.txt', cache: false),
    ]);
    return PictureBook.parse(code, texts[0], texts[1])..addPatterns(texts[2]);
  }

  factory PictureBook.parse(String code, String index, String text) {
    final outlines = <String, List<String>>{};
    for (final line in index.trim().split('\n')) {
      final row = line.trim().split('|');
      if (row.first.startsWith('local-') && row.first != 'local-$code') {
        continue;
      }
      if (row.length != 4 || outlines.containsKey(row.first)) {
        throw FormatException('Check subject ${row.first}');
      }
      outlines[row.first] = row;
    }
    final topics = <PictureTopic>[];
    for (final block in text.trim().split('#').skip(1)) {
      final lines = block.trim().split('\n');
      final header = lines.removeAt(0).trim().split('|');
      final id = header.first;
      final info = outlines.remove(id);
      if (info == null) throw FormatException('Unknown or duplicate topic $id');
      final concepts = info[3].split(',');
      if (concepts.length != lines.length || header.length != 3) {
        throw FormatException('Mismatched picture topic $code/$id');
      }
      final topic = PictureTopic(
        code,
        id,
        info[1],
        info[2],
        header[1],
        header[2],
      );
      for (final (i, line) in lines.indexed) {
        final fields = line.trim().split('|');
        if (fields.length != const {'ko': 4, 'es': 3, 'zh': 5, 'ja': 6}[code] ||
            fields.any((f) => f.trim().isEmpty)) {
          throw FormatException('Check $code/$id at ${concepts[i]}');
        }
        final paired = code == 'zh' || code == 'ja';
        topic.words.add(
          PictureWord(
            topic,
            i,
            concepts[i],
            fields[0],
            paired
                ? fields[1]
                : code == 'ko'
                ? fields[3]
                : '',
            fields[paired ? 2 : 1],
            paired ? fields[3] : '',
            fields[paired ? 4 : 2],
            code == 'ja' ? fields[5] : '',
          ),
        );
      }
      topics.add(topic);
    }
    if (outlines.isNotEmpty) throw FormatException('Missing ${outlines.keys}');
    final local = topics.singleWhere((t) => t.id.startsWith('local-'));
    topics.remove(local);
    topics.insert(1, local);
    return PictureBook(code, topics);
  }

  /// Every option has a complete authored sentence. Inserting a bare noun
  /// would lose counters, particles and agreement in these four languages.
  void addPatterns(String text) {
    final todo = {for (final t in topics) t.id: t};
    for (final section in text.trim().split('#').skip(1)) {
      final lines = section.trim().split('\n');
      final head = lines.removeAt(0).trim().split('|');
      final topic = todo.remove(head.first);
      if (topic == null ||
          head.length != 3 ||
          lines.length != 5 ||
          head.any((s) => s.trim().isEmpty)) {
        throw FormatException('Invalid pattern $code/${head.first}');
      }
      final options = <PictureWord, PictureLine>{};
      for (final line in lines) {
        final f = line.trim().split('|');
        final w = topic.words.where((w) => w.english == f.first).firstOrNull;
        if (w == null ||
            options.containsKey(w) ||
            f.length != (code == 'ja' || code == 'zh' ? 4 : 3) ||
            f.any((s) => s.trim().isEmpty)) {
          throw FormatException('Check $code/${topic.id}/${f.first}');
        }
        options[w] = (
          text: f[1],
          english: f[2],
          reading: f.length == 4 ? f[3] : '',
        );
      }
      topic.pattern = PicturePattern(head[1], head[2], options);
    }
    if (todo.isNotEmpty) {
      throw FormatException('Missing pattern in $code ${todo.keys}');
    }
  }

  late final List<PictureWord> all = topics.expand((t) => t.words).toList();
  List<PictureWord> search(String query, Set<String>? saved) {
    final q = normalized(query);
    final exact = <PictureWord>[],
        starts = <PictureWord>[],
        partial = <PictureWord>[],
        group = <PictureWord>[];
    for (final w in all) {
      if (saved != null && !saved.contains(w.key)) continue;
      if (q.isEmpty || w.labels.contains(q)) {
        exact.add(w);
      } else if (w.labels.any((s) => s.startsWith(q))) {
        starts.add(w);
      } else if (w.labels.any(
        (s) => containsQuery(s, q, japanese: code == 'ja'),
      )) {
        partial.add(w);
      } else if (w.topic.matches(q)) {
        group.add(w);
      }
    }
    return [...exact, ...starts, ...partial, ...group];
  }
}

typedef PictureLine = ({String text, String english, String reading});

class PicturePattern {
  final String action, note;
  final Map<PictureWord, PictureLine> options;
  PicturePattern(this.action, this.note, this.options);
}

class PictureTopic {
  PicturePattern? pattern;
  final String code, id, title, section, localTitle, tip;
  final words = <PictureWord>[];
  PictureTopic(
    this.code,
    this.id,
    this.title,
    this.section,
    this.localTitle,
    this.tip,
  );
  late final _tags =
      [
        title,
        localTitle,
        section,
        _otherNames[id] ?? '',
      ].map(normalized).toList();
  bool matches(String q) => _tags.any((s) => s.contains(q));
  String get artwork => switch (id) {
    'local-ko' || 'local-zh' => 'local1',
    'local-es' || 'local-ja' => 'local2',
    _ => id,
  };
}

class PictureWord {
  final PictureTopic topic;
  final int index;
  final String english,
      word,
      reading,
      example,
      pronunciation,
      translation,
      kana;
  PictureWord(
    this.topic,
    this.index,
    this.english,
    this.word,
    this.reading,
    this.example,
    this.pronunciation,
    this.translation,
    this.kana,
  );
  String get key => 'picture/${topic.code}/${topic.id}/$english';
  int get cell => index + (['local-zh', 'local-es'].contains(topic.id) ? 8 : 0);
  late final labels =
      [
        word,
        english,
        reading,
        kana,
        if (topic.code == 'es')
          word.replaceFirst(RegExp(r'^(?:el|la|los|las) '), ''),
        ...?_aliases[english]?.split('|'),
        ...?_regional[topic.code]?[english]?.split('|'),
      ].where((v) => v.isNotEmpty).map(normalized).toSet();
}

const _otherNames = <String, String>{
  'cafe': 'coffee shop bakery dessert beverages café drinks snacks',
  'body': 'anatomy face body parts pain',
  'health': 'medicine clinic doctor symptoms sick hurt illness',
  'street': 'city neighbourhood directions buildings',
  'veg': 'market produce',
  'shop': 'shopping groceries supermarket ingredients',
  'bag': 'essentials travel money mobile',
  'travel': 'transportation vehicles station',
  'wear': 'clothing clothes accessories wardrobe shoes',
  'home': 'living room furniture apartment bedroom',
  'bath': 'bathroom laundry cleaning toiletries',
  'kitchen': 'cooking utensils appliances cutlery',
  'desk': 'office school stationery computer work technology',
  'weather': 'seasons forecast sky temperature',
  'hobby': 'hobbies sports music activities exercise',
  'pets': 'pets farm wildlife',
  'park': 'nature outdoors garden playground',
};
const _regional = <String, Map<String, String>>{
  'ko': {
    'vanilla latte': '바닐라 라떼',
    'strawberry milkshake': '딸기 쉐이크',
    'mobile phone': '핸드폰|휴대폰|스마트폰',
    'eggs': '계란|달걀',
    'dog': '강아지',
    'high-speed train': 'KTX',
    'cough syrup': '기침 시럽',
    'iced coffee': '아아|아이스 아메리카노',
  },
  'es': {
    'television': 'tele|televisión',
    'pen': 'boli|bolígrafo',
    'trainers': 'zapatillas deportivas',
    'fridge': 'frigorífico|nevera',
    'convenience store': 'tienda de conveniencia|tienda 24 horas',
  },
  'ja': {'mobile phone': '携帯|けいたい', 'underground train': '地下鉄|ちかてつ'},
  'zh': {
    'Americano': '美式',
    'mobile phone': '手机',
    'taxi': '的士|出租车',
    'soup dumplings': '小笼|小笼包',
    'pan-fried buns': '生煎包',
  },
};
const _aliases = <String, String>{
  'Americano': 'coffee|black coffee|caffè americano',
  'strawberry milkshake': 'strawberry shake|strawberry smoothie',
  'cookie': 'biscuit',
  'takeaway cup': 'to go cup',
  'belly': 'stomach|tummy|abdomen',
  'foot': 'feet',
  'eye': 'eyes',
  'ear': 'ears',
  'leg': 'legs',
  'hand': 'hands',
  'arm': 'arms',
  'knee': 'knees',
  'finger': 'fingers',
  'shoulder': 'shoulders',
  'aubergine': 'eggplant',
  'chilli pepper': 'chili',
  'spring onion': 'scallion|green onion',
  'prawns': 'shrimp',
  'cooking oil': 'oil',
  'yoghurt': 'yogurt',
  'sweetcorn': 'corn',
  'lift': 'elevator',
  'pedestrian crossing': 'crosswalk|zebra crossing',
  'bin': 'trash can|garbage|rubbish',
  'ATM': 'cash machine',
  'postbox': 'mailbox',
  'underground train': 'subway|metro|tube',
  'lorry': 'truck',
  'motorbike': 'motorcycle',
  'bicycle': 'bike',
  'plane': 'airplane|aeroplane',
  'autumn': 'fall',
  'cold': 'freezing',
  'fridge': 'refrigerator',
  'kitchen knife': 'knife',
  'chopping board': 'cutting board',
  'wardrobe': 'closet',
  'sofa': 'couch',
  'television': 'TV',
  'toilet': 'toilet bowl',
  'jumper': 'sweater|pullover',
  'trainers': 'sneakers|running shoes',
  'cap': 'hat',
  'mobile phone': 'smartphone|cellphone',
  'earbuds': 'earphones',
  'cash': 'money',
  'bank card': 'credit card|debit card',
  'plaster': 'band aid|adhesive bandage',
  'tablets': 'pills',
  'face mask': 'mask',
  'laptop': 'computer',
  'eraser': 'rubber',
  'playing football': 'soccer',
  'taking photos': 'photography',
  'cycling': 'biking',
  'gimbap': 'kimbap',
  'shaved ice': 'bingsu',
  'grilled pork belly': 'samgyeopsal',
  'soup dumplings': 'xiaolongbao',
  'pan-fried buns': 'shengjianbao',
  'fried dough sticks': 'youtiao',
  'rice ball': 'onigiri',
  'octopus balls': 'takoyaki',
  'grilled chicken skewers': 'yakitori',
  'fish-shaped cake': 'taiyaki',
  'potato omelette': 'omelet|tortilla',
  'milk coffee': 'café con leche',
};

/// Prefer missed items across visits. Correct words return after increasing
/// intervals. A learner can always practise a whole topic ahead of schedule.
List<PictureWord> pictureRound(
  List<PictureWord> source,
  Map<String, dynamic> recall, {
  Random? random,
}) {
  final words = source.toList()..shuffle(random);
  int due(PictureWord w) => recall[w.key]?['due'] as int? ?? 0;
  int priority(PictureWord w) =>
      recall.containsKey(w.key) && recall[w.key]['level'] == 0 ? -1 : due(w);
  words.sort((a, b) => priority(a).compareTo(priority(b)));
  return words.take(8).toList();
}

List<PictureWord> pictureChoices(
  PictureWord target,
  List<PictureWord> pool, {
  Random? random,
}) {
  final others =
      pool.where((w) => w.key != target.key && w.word != target.word).toList()
        ..shuffle(random);
  final choices = [target];
  final names = {target.word};
  for (final w in others) {
    if (names.add(w.word)) choices.add(w);
    if (choices.length == 4) break;
  }
  return choices..shuffle(random);
}
