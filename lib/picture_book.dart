import 'dart:math';
import 'package:flutter/services.dart';
import 'model.dart';

/// Headwords and examples stay independent of lesson downloads and revisions.
/// All five Korean courses share the same book.
class PictureBook {
  final String code;
  final List<PictureTopic> topics;
  PictureBook(this.code, this.topics);

  static List<String> indices(String code) => [
    'subjects',
    if (code == 'ko') 'subjects-ko',
  ];

  static Future<PictureBook> load(String code) async {
    final texts = await Future.wait([
      for (final file in [code, 'frames-$code', ...indices(code)])
        rootBundle.loadString('course/pictures/$file.txt', cache: false),
    ]);
    final index = texts.skip(2).map((s) => s.trim()).join('\n');
    return PictureBook.parse(code, index, texts[0])..addPatterns(texts[1]);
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
        (s) =>
            code == 'ko'
                ? s.contains(q)
                : containsQuery(s, q, japanese: code == 'ja'),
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
  bool titled(String q) => _tags.take(2).any((s) => s.contains(q));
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
  late final String key = 'picture/${topic.code}/${topic.id}/$english';
  int get cell => index + (['local-zh', 'local-es'].contains(topic.id) ? 8 : 0);
  late final labels =
      [
        word,
        english,
        reading,
        kana,
        if (topic.code == 'ko') _initials(word),
        if (topic.code == 'es')
          word.replaceFirst(RegExp(r'^(?:el|la|los|las) '), ''),
        ...?_aliases[english]?.split('|'),
        ...?_regional[topic.code]?[english]?.split('|'),
      ].where((v) => v.isNotEmpty).map(normalized).toSet();
}

// Korean keyboards use compatibility jamo when typing just the first
// consonant of each syllable, for example ㅈㅎㅊㅇ for 지하철역.
String _initials(String word) {
  const leading = 'ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ';
  return [
    for (final ch in word.runes)
      if (ch >= 0xac00 && ch <= 0xd7a3) leading[(ch - 0xac00) ~/ 588],
  ].join();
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
  'k-metro': 'subway station train Seoul public transport underground metro 전철',
  'k-road': 'driving roads traffic transport',
  'k-car': 'car driving garage vehicle repairs 자동차 운전',
  'k-airport': 'flight flying luggage departures travel baggage',
  'k-places': 'shops stores neighbourhood neighborhood places town community',
  'k-pay': 'shopping payment supermarket convenience store money',
  'k-post': 'package courier mail delivery shipping post office',
  'k-hotel': 'hotel accommodation trip travel holiday',
  'k-apartment': 'apartment flat housing real estate renting home 부동산',
  'k-utilities': 'electricity heating cooling plumbing repairs appliances',
  'k-tools': 'tools repair hardware maintenance',
  'k-laundry': 'washing clothes cleaning housework chores',
  'k-recycle': 'recycling trash waste disposal garbage 분리수거 쓰레기',
  'k-rooms': 'apartment flat house furniture bedroom',
  'k-cooking': 'cooking kitchen utensils appliances',
  'k-dining': 'restaurant barbecue ordering delivery takeaway',
  'k-soups': 'soup traditional Korean food lunch dinner',
  'k-snacks': 'Korean street snacks food market dessert',
  'k-sauces': 'ingredients seasoning spices sauces condiments groceries',
  'k-produce': 'vegetables fruit market groceries',
  'k-sea': 'fish shellfish seafood',
  'k-drinks': 'alcohol drinks beverages 음료 술',
  'k-bakery': 'bread dessert sweets pastries',
  'k-family': 'relatives relationships family friends',
  'k-jobs': 'career professions occupations jobs',
  'k-office': 'work business meeting workplace 회사',
  'k-tech': 'electronics technology phone computer gadgets internet',
  'k-school': 'school study education stationery',
  'k-gym': 'fitness exercise workout training 운동',
  'k-sports': 'sports exercise match game 운동',
  'k-music': 'instruments music singing karaoke concert',
  'k-beach': 'beach ocean seaside coast swimming holiday',
  'k-trail': 'camping hiking mountain outdoors nature 등산',
  'k-festivals': 'wedding holidays festivals traditions birthday celebration',
  'k-feel': 'feelings emotions mood 감정',
  'k-routine': 'daily routine verbs meals 일과',
  'k-actions': 'verbs movement actions 동사',
  'k-direction': 'directions position location 길찾기 방향 위치',
  'k-contrast': 'opposites adjectives size comparison 형용사',
  'k-colours': 'colors patterns colour design 색상',
  'k-clinic': 'doctor hospital treatment healthcare 병원',
  'k-pain': 'health injuries pain hurt body parts anatomy symptoms',
  'k-salon': 'haircut hairdresser beauty skin care cosmetics toiletries 미용실',
  'k-fashion': 'clothing clothes shopping shoes accessories 옷',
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
    'green tea': 'tea',
    'subway station': 'metro station|전철역',
    'subway map': '지하철 노선도|metro map',
    'transit card': '교통 카드|티머니|T-money|transport card',
    'ticket machine': '무인발매기|발권기',
    'transfer': 'change trains|갈아타다',
    'priority seat': '교통약자석',
    'platform': '플랫폼|타는 곳',
    'luggage rack': '캐리어 받침대',
    'digital door lock': '도어락|도어록',
    'parcel': 'package',
    'receipt': '영수증',
    'coins': 'coin',
    'shopping trolley': 'shopping cart',
    'queue': 'waiting line',
    'water tap': 'faucet',
    'power socket': 'outlet',
    'rubbish bag': 'garbage bag|trash bag|종량제 봉투',
    'tumble dryer': 'clothes dryer',
    'torch': 'flashlight',
    'tyre': 'tire',
    'flat tyre': 'flat tire',
    'windscreen': 'windshield',
    'boot of a car': 'car trunk',
    'number plate': 'license plate',
    'car park': 'parking lot',
    'pavement': 'sidewalk',
    'petrol station': 'gas station',
    'carry-on bag': 'hand luggage|cabin bag',
    'hair salon': 'hairdressers',
    'fringe': 'bangs',
    'moisturiser': 'moisturizer',
    'sunscreen': '선크림|썬크림|sunblock',
    'zip': 'zipper',
    'grey': 'gray',
    'courgette': 'zucchini',
    'doughnut': 'donut',
    'sweets': 'candy',
    'fish-shaped pastry': 'bungeoppang',
    'soybean paste stew': 'doenjang jjigae',
    'red chilli paste': 'gochujang',
    'black bean noodles': 'jajangmyeon|짜장면|jjajangmyeon',
    'karaoke room': 'noraebang',
    'mother': 'mom|mum|어머니|엄마',
    'father': 'dad|아버지|아빠',
    'neighbour': 'neighbor',
    'haircut': '커트|컷트',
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
