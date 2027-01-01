part of 'main.dart';

typedef Entry = (Lesson, RowData);
List<Entry> cards(Library lib, {Lesson? lesson, bool onlySaved = false}) => [
  for (final l in lesson == null ? lib.course : [lesson])
    for (final r in l.references)
      if (!onlySaved || lib.saved.contains(refKey(l, r))) (l, r),
];
List<RowData> related(Lesson l, RowData r) {
  final id = r['id'] as String;
  final partIds = List<String>.from(r['parts'] ?? []);
  if (partIds.isNotEmpty) {
    return [
      for (final id in partIds)
        if (l.byId[id] != null) l.byId[id]!,
    ];
  }
  if (r['parent'] != null) return [l.byId[r['parent']]!];
  if (id.startsWith('p')) {
    String trim(String t) => t.replaceAll(RegExp('[^가-힣]'), '');
    return l.references
        .where(
          (a) =>
              r['kind'] != a['kind'] &&
              (r['kind'] == 'word'
                  ? trim(a['ko']).contains(trim(r['ko']))
                  : trim(r['ko']).contains(trim(a['ko']))),
        )
        .take(4)
        .toList();
  }
  if (id == 'bridge-word') return [l.byId['bridge']!];
  if (id.contains('-part-')) return [l.byId[id.split('-').first]!];
  return l.references
      .where(
        (a) =>
            r['kind'] == 'word'
                ? a['id'] == 's${id.substring(1)}'
                : a['id'] == 'w${id.substring(1)}' ||
                    a['id'] == '$id-word' ||
                    (a['id'] as String).startsWith('$id-part-'),
      )
      .toList();
}

class Explore extends StatefulWidget {
  final Lesson? lesson;
  final bool savedFirst;
  const Explore({super.key, this.lesson, this.savedFirst = false});
  @override
  State<Explore> createState() => _ExploreState();
}

class _ExploreState extends State<Explore> {
  String query = '';
  int filter = 0;
  bool initialized = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    if (widget.lesson == null &&
        !widget.savedFirst &&
        app(context).browsingPictures) {
      filter = 3;
    }
  }

  late bool saved = widget.savedFirst;
  bool allLevels = false;
  bool pictureSaved = false;
  final searchCache = <RowData, String>{};
  @override
  Widget build(BuildContext c) {
    final lib = app(c), l = widget.lesson;
    final track = l?.track ?? lib.track;
    final code = languageCode(track);
    final scope =
        l != null
            ? [l]
            : allLevels
            ? lib.all.where((unit) => unit.code == code)
            : lib.course;
    final grammar = filter == 2;
    final pictures = filter == 3;
    final general = l == null && !widget.savedFirst;
    final bookmarked = pictures ? pictureSaved : saved;
    final short =
        MediaQuery.sizeOf(c).height - MediaQuery.viewInsetsOf(c).bottom < 510;
    final q = normalized(query);
    bool match(RowData r) =>
        q.isEmpty ||
        containsQuery(
          searchCache.putIfAbsent(
            r,
            () => normalized(
              grammar
                  ? '${r['title']} ${r['pattern']} ${r['explanation']}'
                  : referenceText(r),
            ),
          ),
          q,
          japanese: code == "ja",
        );
    final data = <Entry>[
      if (!pictures)
        for (final unit in scope)
          for (final r in grammar ? unit.grammar : unit.references)
            if ((!saved || lib.saved.contains(refKey(unit, r))) &&
                (grammar ||
                    filter == 0 && r['kind'] == 'sentence' ||
                    filter == 1 && r['kind'] == 'word') &&
                match(r))
              (unit, r),
    ];
    final results = Column(
      children: [
        if (general) short ? const SizedBox.shrink() : topTitle(c, 'Explore'),
        Padding(
          padding: side,
          child: Row(
            children: [
              Expanded(
                child: SearchBox(switch (code) {
                  'zh' => '汉字, pinyin or English',
                  'ja' => '日本語, rōmaji or English',
                  'es' => 'Español or English',
                  _ => pictures ? '한국어, ㅈㅎㅊ or English' : '한국어 or English',
                }, (v) => setState(() => query = v)),
              ),
              IconButton(
                tooltip: bookmarked ? 'Show all' : 'Show saved only',
                isSelected: bookmarked,
                icon: const Icon(Icons.bookmark_border_rounded),
                selectedIcon: const Icon(Icons.bookmark_rounded, color: clay),
                onPressed:
                    () => setState(() {
                      if (pictures) {
                        pictureSaved = !pictureSaved;
                      } else {
                        saved = !saved;
                      }
                    }),
              ),
            ],
          ),
        ),
        if (general)
          _ExploreTabs(
            filter,
            (i) => setState(() {
              lib.browsingPictures = i == 3;
              filter = i;
            }),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 0, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: choices(
                ['Sentences', 'Words', 'Grammar'],
                filter,
                (i) => setState(() => filter = i),
              ),
            ),
          ),
        if (pictures)
          Expanded(child: PictureShelf(query: query, saved: pictureSaved))
        else ...[
          Padding(
            padding: side,
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      if (l == null)
                        FilterChip(
                          label: const Text('All levels'),
                          showCheckmark: true,
                          selected: allLevels,
                          onSelected: (v) => setState(() => allLevels = v),
                        ),
                      Text(
                        '${data.length} ${saved ? "saved" : "results"}',
                        style: style(13, 700, dim),
                      ),
                    ],
                  ),
                ),
                if (data.isNotEmpty && !grammar)
                  if (l == null && MediaQuery.sizeOf(c).width < 430 ||
                      MediaQuery.textScalerOf(c).scale(14) > 17)
                    IconButton(
                      tooltip: 'Swipe cards',
                      icon: const Icon(Icons.style_outlined),
                      onPressed: () => go(c, Deck(data, review: false)),
                    )
                  else
                    TextButton.icon(
                      icon: const Icon(Icons.style_outlined, size: 18),
                      label: const Text('Swipe cards'),
                      onPressed: () => go(c, Deck(data, review: false)),
                    ),
                IconButton(
                  tooltip: 'Reading settings',
                  onPressed: () => readingSettings(c, track),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child:
                data.isEmpty
                    ? ListView(
                      children: [
                        empty(
                          saved
                              ? Icons.bookmark_border_rounded
                              : Icons.search_off_rounded,
                          saved ? 'No saved matches' : 'No matches',
                          saved
                              ? 'Tap the bookmark on a line to keep it here. Try another tab or show all.'
                              : 'Try a shorter search or another tab.',
                        ),
                      ],
                    )
                    : ListView.separated(
                      key: ValueKey('$q$filter$saved$allLevels'),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: data.length,
                      separatorBuilder: (_, _) => gap,
                      itemBuilder: (c, i) {
                        final (unit, r) = data[i];
                        final first = i == 0 || data[i - 1].$1.id != unit.id;
                        final scene =
                            unit.grammar
                                .where(
                                  (g) =>
                                      (g['examples'] as List).firstOrNull ==
                                      r['id'],
                                )
                                .firstOrNull;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (l == null && first)
                              InkWell(
                                onTap: () => openLesson(c, unit),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: label(
                                          '${allLevels ? "L${level(unit.track)}  ·  " : ""}${two(unit.number)}  ·  ${unit.title}',
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: clay,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (!grammar &&
                                query.isEmpty &&
                                !saved &&
                                scene != null &&
                                unit.track != 'ko1')
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Text(
                                  scene['title'],
                                  style: style(16, 800),
                                ),
                              ),
                            if (grammar)
                              GrammarCard(unit, r)
                            else
                              ReferenceCard(unit, r),
                          ],
                        );
                      },
                    ),
          ),
        ],
      ],
    );
    if (general) return results;
    return Scaffold(
      appBar: AppBar(title: Text(l?.title ?? 'Saved lines')),
      body: centered(results),
      bottomNavigationBar: const NowBar(),
    );
  }
}

void readingSettings(BuildContext c, String track) => sheet(
  c,
  Builder(
    builder:
        (c) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reading help', style: style(22, 800)),
            gap,
            ...settings(c, track),
            Text(
              'Tap a line to see its meaning and notes at any time.',
              style: style(14, 500, dim),
            ),
          ],
        ),
  ),
);

class GrammarCard extends StatelessWidget {
  final Lesson l;
  final RowData g;
  const GrammarCard(this.l, this.g, {super.key});
  @override
  Widget build(BuildContext c) => panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(g['title'], style: style(18, 800))),
            star(c, l, g),
          ],
        ),
        Text(g['pattern'], style: native(l, 20, teal)),
        gap,
        Text(g['explanation'], style: style(15, 500, ink, 1.55)),
        gap,
        for (final id in g['examples'])
          if (l.byId[id] != null) smallRef(c, l, l.byId[id]!),
      ],
    ),
  );
}

Widget smallRef(BuildContext c, Lesson l, RowData r) => InkWell(
  onTap: () => reference(c, l, r),
  child: Row(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['ko'], style: native(l, 18)),
              if (app(c).showReading(l))
                Text(r['py'], style: style(14, 600, teal)),
              Text(r['en'], style: style(14, 500, dim)),
            ],
          ),
        ),
      ),
      speaker(c, l, r),
    ],
  ),
);

class ReferenceCard extends StatelessWidget {
  final Lesson l;
  final RowData r;
  const ReferenceCard(this.l, this.r, {super.key});
  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    return panel(
      tap: () => reference(c, l, r),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r['ko'], style: native(l)),
                  if (lib.showReading(l))
                    Text(r['py'], style: style(16, 600, teal, 1.6)),
                  if (lib.setting('meaning')) ...[
                    const SizedBox(height: 5),
                    Text(r['en'], style: style(15, 500, dim, 1.5)),
                  ],
                  if (r['reviewLesson'] != null) ...[
                    gap,
                    label(reviewLabel(l, r['reviewLesson'])),
                  ],
                ],
              ),
            ),
          ),
          Column(children: [speaker(c, l, r), star(c, l, r)]),
        ],
      ),
    );
  }
}

String reviewLabel(Lesson lesson, Object source) {
  final parts = source.toString().split('-');
  final t = parts.length < 2 || parts.first == 'v3' ? 'ko1' : parts.first;
  return t == lesson.track
      ? 'From lesson ${parts.last}'
      : 'Level ${level(t)}  ·  Lesson ${parts.last}';
}

void reference(BuildContext c, Lesson l, RowData r) {
  final lib = app(c);
  final parts = related(l, r);
  final source = r['reviewLesson'];
  final previous =
      source == null
          ? null
          : lib.byId[source is int ? lessonId('ko1', source) : source];
  sheet(
    c,
    Builder(
      builder:
          (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: label('${two(l.number)} · ${l.title}')),
                  speaker(d, l, r),
                  star(d, l, r),
                ],
              ),
              SelectableText(r['ko'], style: native(l, 26)),
              if (l.readingKey != null)
                SelectableText(r['py'], style: style(17, 700, teal, 1.6)),
              const SizedBox(height: 6),
              SelectableText(r['en'], style: style(17, 600, ink, 1.5)),
              if ((r['note'] ?? '').isNotEmpty) ...[
                gap,
                panel(
                  color: mint,
                  border: false,
                  child: Text(r['note'], style: style(15, 600, teal, 1.5)),
                ),
              ],
              if (parts.isNotEmpty) ...[
                space,
                label(r['kind'] == 'word' ? 'In context' : 'Listen in pieces'),
                for (final part in parts) smallRef(d, l, part),
              ],
              if (previous != null)
                TextButton(
                  onPressed: () {
                    Navigator.pop(d);
                    openLesson(c, previous);
                  },
                  child: Text(
                    'From ${levelName(previous.track)} · ${previous.title}',
                  ),
                ),
              gap,
              OutlinedButton.icon(
                icon: const Icon(Icons.headphones_rounded),
                label: Text('In the lesson · ${clock(r['atMs'])}'),
                onPressed: () {
                  Navigator.pop(d);
                  if (lib.player.installed(l)) {
                    lib.player.play(
                      l,
                      fromMs: math.max(0, (r['atMs'] as int) - 250),
                    );
                    openLesson(c, l);
                  } else {
                    go(c, LessonPage(l, cue: r['atMs']));
                  }
                },
              ),
            ],
          ),
    ),
  );
}

class Deck extends StatefulWidget {
  final List<Entry> entries;
  final bool review;
  const Deck(this.entries, {super.key, this.review = true});
  @override
  State<Deck> createState() => _DeckState();
}

class _DeckState extends State<Deck> {
  final controller = PageController(viewportFraction: .95);
  int index = 0;
  final shown = <int>{};
  final rated = <int>{};
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void next(int i) {
    controller.animateToPage(
      i,
      duration: const Duration(milliseconds: 270),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    final count = widget.entries.length;
    void rate(bool value) {
      final (l, r) = widget.entries[index];
      lib.rate(refKey(l, r), value);
      setState(() => rated.add(index));
      next(index + 1);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.review ? 'Saved review' : 'Read at your pace'),
      ),
      body: SafeArea(
        child: centered(
          Column(
            children: [
              Padding(
                padding: side,
                child: progress(math.min(index + 1, count) / count),
              ),
              space,
              Expanded(
                child: PageView.builder(
                  controller: controller,
                  itemCount: count + 1,
                  onPageChanged: (i) {
                    lib.player.stopReference();
                    setState(() => index = i);
                  },
                  itemBuilder: (context, i) {
                    if (i == count) {
                      return Center(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              circle(Icons.done_all_rounded, size: 72),
                              space,
                              Text('That’s the set.', style: style(25, 800)),
                              gap,
                              if (widget.review)
                                Text(
                                  '${rated.length} of $count reviewed',
                                  style: style(15, 600, dim),
                                ),
                              space,
                              FilledButton(
                                onPressed: () => Navigator.pop(c),
                                child: const Text('Done'),
                              ),
                              gap,
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    shown.clear();
                                    rated.clear();
                                  });
                                  controller.jumpToPage(0);
                                },
                                child: const Text('Start again'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    final (l, r) = widget.entries[i];
                    final open = shown.contains(i);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: panel(
                        tap:
                            () => setState(() {
                              if (!shown.add(i)) shown.remove(i);
                            }),
                        child: Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                label(
                                  '${i + 1} of $count  ·  Lesson ${two(l.number)}',
                                ),
                                space,
                                Text(
                                  widget.review ? r['en'] : r['ko'],
                                  style:
                                      widget.review
                                          ? style(25, 800)
                                          : native(l, 30),
                                  textAlign: TextAlign.center,
                                ),
                                if (open ||
                                    !widget.review && lib.showReading(l)) ...[
                                  if (widget.review) ...[
                                    gap,
                                    Text(
                                      r['ko'],
                                      style: native(l, 27),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                  if (l.readingKey != null) ...[
                                    gap,
                                    Text(
                                      r['py'],
                                      style: style(20, 600, teal),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ],
                                space,
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [speaker(c, l, r), star(c, l, r)],
                                ),
                                if (open) ...[
                                  if (!widget.review)
                                    Text(
                                      r['en'],
                                      style: style(19, 700),
                                      textAlign: TextAlign.center,
                                    ),
                                  gap,
                                  Text(
                                    r['note'] ?? '',
                                    style: style(15, 500, dim, 1.5),
                                    textAlign: TextAlign.center,
                                  ),
                                  TextButton(
                                    onPressed: () => reference(c, l, r),
                                    child: const Text('More details'),
                                  ),
                                ] else
                                  Text(
                                    widget.review
                                        ? 'Say it first, then tap to check'
                                        : 'Tap for meaning',
                                    style: style(15, 600, dim),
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
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 18,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous',
                      onPressed: index == 0 ? null : () => next(index - 1),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    if (widget.review &&
                        shown.contains(index) &&
                        index < count) ...[
                      Expanded(
                        child: TextButton(
                          onPressed: () => rate(false),
                          child: const Text('Again'),
                        ),
                      ),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => rate(true),
                          child: const Text('Got it'),
                        ),
                      ),
                    ] else
                      Expanded(
                        child: Text(
                          index < count ? 'Swipe to move on' : '',
                          style: style(14, 600, dim),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Next',
                      onPressed: index < count ? () => next(index + 1) : null,
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
