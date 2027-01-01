part of 'main.dart';

/// Native art coordinates in a 360 x 270 design space. Names link to the
/// shared concepts, so a book on the table can come from another topic.
typedef _Spot = (String, double, double);

class _Scene {
  final String sheet;
  final bool lower;
  final List<_Spot> spots;
  const _Scene(this.sheet, this.lower, this.spots);
}

const _scenes = <String, _Scene>{
  'k-metro': _Scene('panorama-transit', false, [
    ('escalator', 133, 78),
    ('subway map', 215, 51),
    ('passenger', 85, 89),
    ('ticket machine', 213, 125),
    ('station attendant', 277, 105),
    ('locker', 325, 66),
    ('transit card', 173, 220),
    ('fare gate', 256, 204),
  ]),
  'k-apartment': _Scene('panorama-transit', true, [
    ('handbag', 56, 87),
    ('flower', 16, 66),
    ('shoe cabinet', 55, 156),
    ('trainers', 28, 236),
    ('umbrella', 99, 149),
    ('door', 167, 66),
    ('digital door lock', 223, 90),
    ('clock', 316, 29),
    ('intercom', 287, 84),
    ('parcel', 187, 199),
    ('slippers', 250, 244),
  ]),
  'k-dining': _Scene('panorama-table', false, [
    ('soju', 88, 73),
    ('glass', 67, 113),
    ('bean sprouts', 135, 97),
    ('lettuce', 277, 119),
    ('water jug', 338, 98),
    ('tongs', 59, 160),
    ('grill', 127, 139),
    ('grilled pork belly', 173, 163),
    ('scissors', 308, 176),
    ('side dish', 48, 204),
    ('kimchi', 108, 222),
    ('garlic', 176, 225),
    ('rice', 239, 200),
    ('chopsticks', 265, 236),
    ('call button', 326, 224),
  ]),
  'k-snacks': _Scene('panorama-table', true, [
    ('light bulb', 65, 39),
    ('apron', 124, 128),
    ('tteokbokki', 62, 186),
    ('fish cake skewer', 200, 165),
    ('fish-shaped pastry', 291, 153),
    ('gimbap', 128, 235),
    ('Korean corn dog', 243, 225),
    ('paper cup', 327, 216),
  ]),
  'k-beach': _Scene('panorama-getaway', false, [
    ('beach parasol', 72, 45),
    ('cloud', 217, 51),
    ('island', 214, 107),
    ('lighthouse', 331, 85),
    ('ferry', 104, 120),
    ('sea', 31, 137),
    ('wave', 184, 173),
    ('swimming ring', 92, 221),
    ('sandals', 174, 233),
    ('starfish', 252, 237),
    ('seashell', 301, 250),
    ('sand', 223, 208),
  ]),
  'k-trail': _Scene('panorama-getaway', true, [
    ('peak', 112, 44),
    ('pine tree', 284, 39),
    ('trail sign', 333, 86),
    ('waterfall', 52, 126),
    ('stream', 67, 179),
    ('tent', 238, 129),
    ('sleeping bag', 199, 176),
    ('lantern', 245, 183),
    ('backpack', 298, 180),
    ('hiking boots', 254, 230),
    ('campfire', 151, 225),
    ('rock', 73, 224),
  ]),
  'cafe': _Scene('stops', false, [
    ('orange juice', 76, 92),
    ('flower', 187, 40),
    ('strawberry milkshake', 304, 73),
    ('Americano', 123, 136),
    ('croissant', 235, 128),
    ('sandwich', 60, 189),
    ('cookie', 178, 191),
    ('slice of cake', 288, 194),
  ]),
  'fruit': _Scene('stops', true, [
    ('banana', 69, 98),
    ('pear', 173, 100),
    ('grapes', 278, 95),
    ('orange', 52, 150),
    ('apple', 185, 150),
    ('peach', 289, 151),
    ('watermelon', 80, 222),
    ('strawberry', 178, 220),
    ('pineapple', 287, 219),
  ]),
  'home': _Scene('places', false, [
    ('window', 158, 66),
    ('curtains', 79, 69),
    ('clock', 264, 34),
    ('bookshelf', 330, 77),
    ('lamp', 268, 84),
    ('sofa', 151, 147),
    ('pillow', 99, 139),
    ('armchair', 321, 197),
    ('table', 132, 219),
    ('book', 188, 217),
    ('flower', 213, 176),
  ]),
  'street': _Scene('places', true, [
    ('pharmacy', 51, 94),
    ('bridge', 188, 86),
    ('convenience store', 308, 97),
    ('traffic lights', 148, 76),
    ('bus', 223, 117),
    ('taxi', 252, 164),
    ('bus stop', 319, 144),
    ('pedestrian crossing', 190, 173),
    ('street lamp', 124, 112),
    ('bench', 82, 212),
    ('postbox', 159, 213),
    ('bin', 198, 229),
  ]),
  'park': _Scene('outside', false, [
    ('tree', 50, 53),
    ('mountain', 201, 75),
    ('sun', 246, 26),
    ('kite', 321, 24),
    ('bridge', 156, 119),
    ('pond', 218, 147),
    ('fountain', 290, 125),
    ('swing', 45, 159),
    ('slide', 121, 166),
    ('flower', 57, 232),
    ('ball', 127, 207),
    ('path', 232, 235),
    ('grass', 181, 183),
  ]),
  'desk': _Scene('outside', true, [
    ('laptop', 74, 81),
    ('mouse', 236, 82),
    ('headphones', 304, 67),
    ('notebook', 63, 206),
    ('pen', 118, 210),
    ('book', 173, 163),
    ('scissors', 230, 179),
    ('ruler', 263, 141),
    ('pencil', 292, 221),
    ('eraser', 323, 197),
    ('mug', 320, 151),
    ('paper clip', 324, 242),
  ]),
  'body': _Scene('figure', false, [
    ('head', 270, 24),
    ('hair', 96, 32),
    ('eye', 76, 86),
    ('ear', 156, 108),
    ('nose', 102, 108),
    ('mouth', 101, 136),
    ('neck', 100, 193),
    ('shoulder', 246, 54),
    ('chest', 276, 65),
    ('belly', 270, 96),
    ('arm', 304, 86),
    ('hand', 218, 124),
    ('finger', 326, 134),
    ('leg', 282, 198),
    ('knee', 256, 169),
    ('foot', 252, 240),
  ]),
  'kitchen': _Scene('figure', true, [
    ('fridge', 115, 115),
    ('microwave', 279, 26),
    ('glass', 292, 186),
    ('kettle', 222, 123),
    ('rice cooker', 279, 125),
    ('apron', 335, 105),
    ('frying pan', 73, 202),
    ('chopping board', 131, 211),
    ('kitchen knife', 177, 202),
    ('bowl', 244, 185),
    ('plate', 228, 222),
    ('mug', 319, 219),
    ('tomato', 148, 189),
  ]),
};

/// Display a source rectangle from an atlas without decoding a full-sized
/// image for every tile. Flutter shares the decoded sheet across a grid.
class PictureArt extends StatelessWidget {
  final PictureWord word;
  final bool small;
  const PictureArt(this.word, {super.key, this.small = false});
  @override
  Widget build(BuildContext c) {
    final i = word.cell;
    final name = word.topic.artwork;
    final row = i ~/ 4;
    final col = i % 4;
    final ys = _rowCuts[name] ?? _even;
    final xs = _columnCuts[(name, row)] ?? _even;
    final top = ys[row], bottom = ys[row + 1];
    final left = xs[col], right = xs[col + 1];
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: right - left,
            height: bottom - top,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: -left,
                  top: -top,
                  width: 1000,
                  height: 1000,
                  child: Image.asset(
                    'assets/pictures/$name.webp',
                    cacheWidth: small ? 736 : null,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// The hand-painted sheets have slightly uneven margins. Coordinates are
// measured in thousandths of the sheet. Each row can have its own cuts.
const _even = <double>[0, 250, 500, 750, 1000];
const _rowCuts = <String, List<double>>{
  'bag': [0, 257, 507, 754, 1000],
  'cafe': [0, 253, 500, 750, 1000],
  'desk': [0, 251, 502, 750, 1000],
  'fruit': [0, 255, 503, 750, 1000],
  'hobby': [0, 260, 505, 751, 1000],
  'kitchen': [0, 251, 501, 747, 1000],
  'local1': [0, 263, 500, 750, 1000],
  'local2': [0, 260, 505, 750, 1000],
  'street': [0, 251, 500, 750, 1000],
  'veg': [0, 253, 500, 750, 1000],
  'wear': [0, 250, 502, 750, 1000],
  'weather': [0, 250, 500, 740, 1000],
  'k-airport': [0, 256, 505, 750, 1000],
  'k-bakery': [0, 253, 500, 750, 1000],
  'k-beach': [0, 250, 500, 746, 1000],
  'k-car': [0, 251, 502, 750, 1000],
  'k-clinic': [0, 253, 500, 750, 1000],
  'k-contrast': [0, 248, 499, 750, 1000],
  'k-cooking': [0, 254, 500, 750, 1000],
  'k-dining': [0, 265, 519, 750, 1000],
  'k-drinks': [0, 250, 500, 745, 1000],
  'k-family': [0, 250, 499, 750, 1000],
  'k-feel': [0, 247, 497, 750, 1000],
  'k-festivals': [0, 250, 500, 752, 1000],
  'k-gym': [0, 250, 499, 750, 1000],
  'k-hotel': [0, 254, 504, 750, 1000],
  'k-jobs': [0, 253, 502, 754, 1000],
  'k-laundry': [0, 250, 500, 749, 1000],
  'k-office': [0, 250, 500, 749, 1000],
  'k-pay': [0, 252, 500, 750, 1000],
  'k-post': [0, 254, 507, 755, 1000],
  'k-produce': [0, 265, 504, 750, 1000],
  'k-rooms': [0, 268, 536, 755, 1000],
  'k-routine': [0, 251, 500, 748, 1000],
  'k-salon': [0, 253, 502, 750, 1000],
  'k-sauces': [0, 256, 501, 759, 1000],
  'k-school': [0, 253, 501, 752, 1000],
  'k-sea': [0, 258, 500, 750, 1000],
  'k-snacks': [0, 251, 500, 749, 1000],
  'k-soups': [0, 255, 507, 750, 1000],
  'k-sports': [0, 254, 500, 750, 1000],
  'k-tools': [0, 250, 501, 750, 1000],
  'k-trail': [0, 252, 500, 750, 1000],
  'k-utilities': [0, 251, 505, 752, 1000],
};
const _columnCuts = <(String, int), List<double>>{
  ('bag', 3): [0, 250, 495, 750, 1000],
  ('bath', 2): [0, 249, 500, 750, 1000],
  ('cafe', 2): [0, 248, 498, 750, 1000],
  ('desk', 0): [0, 253, 500, 750, 1000],
  ('desk', 3): [0, 250, 487, 750, 1000],
  ('health', 2): [0, 250, 495, 750, 1000],
  ('health', 3): [0, 250, 498, 750, 1000],
  ('hobby', 1): [0, 250, 500, 751, 1000],
  ('hobby', 2): [0, 242, 500, 750, 1000],
  ('hobby', 3): [0, 250, 475, 740, 1000],
  ('home', 0): [0, 257, 500, 750, 1000],
  ('home', 1): [0, 255, 500, 750, 1000],
  ('local1', 0): [0, 254, 500, 750, 1000],
  ('local1', 1): [0, 254, 500, 751, 1000],
  ('local1', 2): [0, 248, 494, 750, 1000],
  ('local1', 3): [0, 248, 493, 746, 1000],
  ('local2', 0): [0, 250, 500, 734, 1000],
  ('local2', 1): [0, 253, 500, 740, 1000],
  ('local2', 2): [0, 250, 497, 750, 1000],
  ('local2', 3): [0, 245, 500, 733, 1000],
  ('park', 1): [0, 250, 497, 752, 1000],
  ('pets', 2): [0, 254, 500, 750, 1000],
  ('shop', 0): [0, 250, 500, 744, 1000],
  ('shop', 2): [0, 250, 500, 749, 1000],
  ('street', 0): [0, 250, 495, 749, 1000],
  ('street', 1): [0, 250, 498, 742, 1000],
  ('street', 3): [0, 250, 498, 749, 1000],
  ('travel', 2): [0, 251, 500, 750, 1000],
  ('veg', 3): [0, 250, 499, 750, 1000],
  ('weather', 0): [0, 250, 499, 750, 1000],
  ('weather', 1): [0, 250, 499, 746, 1000],
  ('weather', 2): [0, 250, 497, 750, 1000],
  ('weather', 3): [0, 250, 499, 750, 1000],
  ('k-actions', 0): [0, 250, 500, 724, 1000],
  ('k-actions', 1): [0, 250, 474, 750, 1000],
  ('k-actions', 2): [0, 247, 486, 750, 1000],
  ('k-actions', 3): [0, 216, 500, 743, 1000],
  ('k-airport', 3): [0, 250, 500, 746, 1000],
  ('k-apartment', 3): [0, 251, 500, 750, 1000],
  ('k-bakery', 1): [0, 250, 496, 750, 1000],
  ('k-bakery', 2): [0, 250, 500, 752, 1000],
  ('k-bakery', 3): [0, 250, 498, 750, 1000],
  ('k-beach', 1): [0, 250, 500, 743, 1000],
  ('k-beach', 3): [0, 250, 500, 748, 1000],
  ('k-car', 1): [0, 252, 500, 750, 1000],
  ('k-clinic', 2): [0, 250, 496, 750, 1000],
  ('k-clinic', 3): [0, 249, 500, 750, 1000],
  ('k-colours', 0): [0, 254, 500, 744, 1000],
  ('k-colours', 1): [0, 255, 500, 744, 1000],
  ('k-colours', 2): [0, 255, 500, 745, 1000],
  ('k-colours', 3): [0, 255, 500, 744, 1000],
  ('k-contrast', 0): [0, 260, 500, 750, 1000],
  ('k-contrast', 1): [0, 250, 494, 750, 1000],
  ('k-contrast', 3): [0, 250, 496, 752, 1000],
  ('k-cooking', 1): [0, 250, 493, 751, 1000],
  ('k-cooking', 3): [0, 250, 496, 745, 1000],
  ('k-dining', 0): [0, 250, 501, 750, 1000],
  ('k-dining', 2): [0, 252, 484, 735, 1000],
  ('k-dining', 3): [0, 260, 495, 750, 1000],
  ('k-direction', 3): [0, 250, 499, 748, 1000],
  ('k-drinks', 3): [0, 250, 500, 742, 1000],
  ('k-family', 0): [0, 250, 501, 750, 1000],
  ('k-family', 2): [0, 250, 496, 747, 1000],
  ('k-fashion', 3): [0, 250, 500, 749, 1000],
  ('k-feel', 0): [0, 248, 498, 749, 1000],
  ('k-feel', 1): [0, 250, 493, 734, 1000],
  ('k-feel', 2): [0, 239, 498, 750, 1000],
  ('k-feel', 3): [0, 236, 492, 747, 1000],
  ('k-festivals', 1): [0, 242, 499, 752, 1000],
  ('k-festivals', 2): [0, 250, 496, 750, 1000],
  ('k-festivals', 3): [0, 250, 492, 750, 1000],
  ('k-hotel', 0): [0, 250, 500, 749, 1000],
  ('k-hotel', 1): [0, 252, 500, 748, 1000],
  ('k-hotel', 2): [0, 250, 494, 750, 1000],
  ('k-hotel', 3): [0, 245, 500, 751, 1000],
  ('k-jobs', 0): [0, 250, 496, 750, 1000],
  ('k-jobs', 1): [0, 248, 485, 750, 1000],
  ('k-jobs', 3): [0, 248, 496, 751, 1000],
  ('k-laundry', 2): [0, 251, 500, 750, 1000],
  ('k-music', 2): [0, 249, 500, 750, 1000],
  ('k-pain', 1): [0, 250, 500, 749, 1000],
  ('k-pay', 2): [0, 249, 500, 750, 1000],
  ('k-pay', 3): [0, 245, 500, 750, 1000],
  ('k-places', 0): [0, 250, 500, 746, 1000],
  ('k-places', 1): [0, 250, 497, 750, 1000],
  ('k-places', 2): [0, 248, 500, 749, 1000],
  ('k-places', 3): [0, 250, 499, 748, 1000],
  ('k-post', 1): [0, 250, 500, 748, 1000],
  ('k-produce', 0): [0, 250, 497, 749, 1000],
  ('k-produce', 1): [0, 252, 500, 750, 1000],
  ('k-produce', 2): [0, 250, 500, 747, 1000],
  ('k-produce', 3): [0, 250, 500, 749, 1000],
  ('k-recycle', 1): [0, 250, 500, 745, 1000],
  ('k-recycle', 2): [0, 250, 499, 750, 1000],
  ('k-recycle', 3): [0, 250, 500, 736, 1000],
  ('k-rooms', 1): [0, 250, 500, 749, 1000],
  ('k-rooms', 2): [0, 241, 496, 750, 1000],
  ('k-routine', 0): [0, 250, 500, 747, 1000],
  ('k-routine', 1): [0, 250, 499, 750, 1000],
  ('k-routine', 3): [0, 250, 500, 747, 1000],
  ('k-school', 1): [0, 239, 500, 750, 1000],
  ('k-school', 3): [0, 239, 496, 750, 1000],
  ('k-sea', 0): [0, 246, 499, 751, 1000],
  ('k-sea', 2): [0, 246, 499, 748, 1000],
  ('k-sea', 3): [0, 249, 495, 753, 1000],
  ('k-snacks', 0): [0, 250, 501, 750, 1000],
  ('k-snacks', 3): [0, 250, 499, 750, 1000],
  ('k-soups', 0): [0, 252, 496, 737, 1000],
  ('k-soups', 1): [0, 253, 495, 741, 1000],
  ('k-soups', 2): [0, 248, 495, 738, 1000],
  ('k-soups', 3): [0, 246, 494, 727, 1000],
  ('k-tools', 3): [0, 245, 500, 750, 1000],
  ('k-trail', 0): [0, 250, 500, 749, 1000],
  ('k-trail', 2): [0, 246, 502, 750, 1000],
  ('k-utilities', 2): [0, 250, 504, 750, 1000],
  ('k-utilities', 3): [0, 250, 497, 750, 1000],
};

class _Backdrop extends StatelessWidget {
  final _Scene scene;
  const _Backdrop(this.scene);
  @override
  Widget build(BuildContext c) => ClipRect(
    child: FittedBox(
      fit: BoxFit.cover,
      alignment:
          scene.sheet == 'figure' && !scene.lower
              ? Alignment.topCenter
              : Alignment.center,
      child: SizedBox(
        width: 360,
        height: 270,
        child: Image.asset(
          'assets/pictures/${scene.sheet}.webp',
          fit: BoxFit.cover,
          alignment: scene.lower ? Alignment.bottomCenter : Alignment.topCenter,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class _Postcards extends StatefulWidget {
  final List<PictureTopic> topics;
  final ValueChanged<PictureTopic> open;
  const _Postcards(this.topics, {super.key, required this.open});
  @override
  State<_Postcards> createState() => _PostcardsState();
}

class _PostcardsState extends State<_Postcards> {
  late final controller = PageController(
    viewportFraction: widget.topics.length == 1 ? 1 : .91,
  );
  int index = 0;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final count = widget.topics.length;
    return Column(
      children: [
        SizedBox(
          height: (MediaQuery.sizeOf(c).width * .48).clamp(168.0, 245.0),
          child: PageView.builder(
            controller: controller,
            itemCount: count,
            onPageChanged: (v) => setState(() => index = v),
            itemBuilder: (c, i) {
              final t = widget.topics[i];
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: count == 1 ? 20 : 5),
                child: Semantics(
                  label: 'Explore scene ${t.title}',
                  button: true,
                  child: GestureDetector(
                    onTap: () => widget.open(t),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          _Backdrop(_scenes[t.id]!),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [.3, 1],
                                colors: [Colors.transparent, Color(0xED0C2528)],
                              ),
                            ),
                          ),
                          if (t.id != 'body')
                            Positioned(
                              left: 17,
                              top: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: cream,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.touch_app_rounded,
                                      size: 15,
                                      color: teal,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Tap to explore',
                                      style: style(12, 800, teal),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Positioned(
                            left: 18,
                            right: 15,
                            bottom: 15,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    t.title,
                                    style: style(24, 800, Colors.white),
                                  ),
                                ),
                                circle(
                                  Icons.arrow_forward_rounded,
                                  size: 38,
                                  bg: cream,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (count > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == index ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == index ? teal : const Color(0xFFB8C7C0),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _InteractiveScene extends StatefulWidget {
  final _Scene scene;
  final PictureTopic topic;
  final PictureBook book;
  const _InteractiveScene(this.scene, this.topic, this.book);
  @override
  State<_InteractiveScene> createState() => _InteractiveSceneState();
}

class _InteractiveSceneState extends State<_InteractiveScene> {
  int? selected;
  late final words = [
    for (final (name, _, _) in widget.scene.spots)
      widget.book.all.singleWhere((w) => w.english == name),
  ];
  void pick(int i) {
    if (selected == i) {
      _openCard(context, words, i);
      return;
    }
    HapticFeedback.selectionClick();
    app(context).openPicture(words[i]);
    setState(() => selected = i);
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    final current = selected == null ? null : words[selected!];
    final spots = widget.scene.spots;
    return panel(
      padding: EdgeInsets.zero,
      color: Colors.white,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: LayoutBuilder(
              builder: (c, b) {
                final factor = b.maxWidth / 360;
                final points = [
                  for (final (_, x, y) in spots) Offset(x * factor, y * factor),
                ];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (e) {
                    int? closest;
                    double distance = math.max(30, 38 * factor);
                    for (final (i, p) in points.indexed) {
                      final d = (p - e.localPosition).distance;
                      if (d < distance) {
                        distance = d;
                        closest = i;
                      }
                    }
                    if (closest != null) pick(closest);
                  },
                  excludeFromSemantics: true,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _Backdrop(widget.scene),
                      for (final (i, p) in points.indexed)
                        Positioned(
                          left: p.dx - 16,
                          top: p.dy - 16,
                          width: 32,
                          height: 32,
                          child: Semantics(
                            button: true,
                            selected: selected == i,
                            label: words[i].english,
                            onTap: () => pick(i),
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 170),
                                width: selected == i ? 22 : 15,
                                height: selected == i ? 22 : 15,
                                decoration: BoxDecoration(
                                  color: selected == i ? teal : clay,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x70000000),
                                      blurRadius: 4,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                child:
                                    selected == i
                                        ? const Icon(
                                          Icons.check_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        )
                                        : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (current == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  const Icon(Icons.touch_app_outlined, color: teal),
                  spacer,
                  Expanded(
                    child: Text(
                      'Tap a dot to learn the word',
                      style: style(15, 700, teal),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _openCard(c, words, selected!),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(15, 10, 0, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    current.word,
                                    style: native(lib.course.first, 20),
                                  ),
                                  if (lib.showPictureReading)
                                    Text(
                                      current.reading,
                                      style: style(14, 700, teal),
                                    ),
                                  Text(
                                    current.english,
                                    style: style(14, 600, dim),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 19,
                            color: teal,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _savePicture(c, current),
              ],
            ),
        ],
      ),
    );
  }
}
