part of 'main.dart';

class _ExploreTabs extends StatelessWidget {
  final int selected;
  final ValueChanged<int> select;
  const _ExploreTabs(this.selected, this.select);
  @override
  Widget build(BuildContext context) {
    const titles = ['Sentences', 'Words', 'Grammar', 'Pictures'];
    return LayoutBuilder(
      builder: (c, constraints) {
        final scale = MediaQuery.textScalerOf(c).scale(13) / 13;
        final wide = constraints.maxWidth >= 318 * scale;
        final inset = wide ? 16.0 : 6.0;
        final tabs = Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (i, t) in titles.indexed)
              Semantics(
                selected: selected == i,
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => select(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    alignment: Alignment.center,
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.symmetric(horizontal: wide ? 4 : 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          width: 3,
                          color: selected == i ? clay : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      t,
                      style: style(13, 800, selected == i ? clay : dim),
                    ),
                  ),
                ),
              ),
          ],
        );
        return Container(
          margin: const EdgeInsets.only(top: 4),
          padding: EdgeInsets.symmetric(horizontal: inset),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: (constraints.maxWidth - 2 * inset).clamp(
                  0.0,
                  double.infinity,
                ),
              ),
              child: tabs,
            ),
          ),
        );
      },
    );
  }
}

class SavedPictures extends StatefulWidget {
  const SavedPictures({super.key});
  @override
  State<SavedPictures> createState() => _SavedPicturesState();
}

class _SavedPicturesState extends State<SavedPictures> {
  String query = '';
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Saved pictures')),
    body: centered(
      Column(
        children: [
          Padding(
            padding: side,
            child: SearchBox(
              'Search saved pictures',
              (s) => setState(() => query = s),
            ),
          ),
          Expanded(child: PictureShelf(query: query, saved: true)),
        ],
      ),
    ),
    bottomNavigationBar: const NowBar(),
  );
}

void _pictureSettings(BuildContext context) => sheet(
  context,
  Builder(
    builder: (c) {
      final lib = app(c);
      final reading =
          languageCode(lib.track) == 'ko'
              ? ('pictureKorean', 'Korean romanization')
              : readingHelp(lib.track);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Picture labels', style: style(22, 800)),
          gap,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show labels'),
            subtitle: const Text(
              'Hide them to name each picture before you tap.',
            ),
            value: lib.pictureLabels,
            onChanged: (v) => lib.change('pictureLabels', v),
          ),
          if (reading != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(reading.$2),
              subtitle: Text(
                reading.$1 == 'pictureKorean'
                    ? 'Show a reading below each Korean word.'
                    : 'Applies to this language throughout Najimi.',
              ),
              value: lib.showPictureReading,
              onChanged: (v) => lib.change(reading.$1, v),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('English under pictures'),
            subtitle: const Text(
              'Open a picture to see the meaning at any time.',
            ),
            value: lib.setting('pictureEnglish'),
            onChanged: (v) => lib.change('pictureEnglish', v),
          ),
        ],
      );
    },
  ),
);

class PictureShelf extends StatelessWidget {
  final String query;
  final bool saved;
  const PictureShelf({super.key, required this.query, required this.saved});
  @override
  Widget build(BuildContext c) {
    final lib = app(c), code = languageCode(lib.track);
    return FutureBuilder<PictureBook>(
      future: lib.pictures(code),
      builder: (c, s) {
        if (s.hasError) {
          return ListView(
            children: [
              empty(
                Icons.broken_image_outlined,
                'Couldn’t open pictures',
                'Try reopening Najimi.',
              ),
            ],
          );
        }
        final book = s.data;
        if (book == null || book.code != code) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!saved && query.trim().isEmpty) {
          return _PictureIndex(book, key: ValueKey(code));
        }
        final words = book.search(query, saved ? lib.saved : null);
        if (words.isEmpty) {
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              empty(
                saved
                    ? Icons.bookmark_border_rounded
                    : Icons.search_off_rounded,
                saved && query.isEmpty
                    ? 'No saved pictures yet'
                    : 'No matching pictures',
                saved && query.isEmpty
                    ? 'Open a picture and tap the bookmark to keep it here.'
                    : 'Try the name of an object or a topic in English or ${language(lib.track)}.',
              ),
            ],
          );
        }
        return _PictureGrid(
          key: ValueKey('$query/$saved'),
          words,
          book,
          results: true,
          searchTerm: saved ? '' : normalized(query),
        );
      },
    );
  }
}

class _PictureIndex extends StatefulWidget {
  final PictureBook book;
  const _PictureIndex(this.book, {super.key});
  @override
  State<_PictureIndex> createState() => _PictureIndexState();
}

class _PictureIndexState extends State<_PictureIndex> {
  String section = 'All topics';
  final controller = ScrollController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final book = widget.book;
    final lib = app(c);
    final seen = lib.seenPictures;
    final sections = [
      'All topics',
      ...book.topics.map((t) => t.section).toSet(),
    ];
    final topics =
        book.topics
            .where((t) => section == sections.first || t.section == section)
            .toList();
    final scenes = [
      for (final t in topics)
        if (_scenes.containsKey(t.id) && t.id.startsWith('k-')) t,
      for (final t in topics)
        if (_scenes.containsKey(t.id) && !t.id.startsWith('k-')) t,
    ];
    final other = topics.where((t) => !_scenes.containsKey(t.id)).toList();
    final bookmarks = lib.saved;
    final savedCount = book.all.where((w) => bookmarks.contains(w.key)).length;
    final collection = topics.expand((t) => t.words).toList();
    final seenCount = collection.where((w) => seen.contains(w.key)).length;
    void open(PictureTopic topic) => go(c, _PictureTopicPage(topic, book));
    final count = MaterialLocalizations.of(c).formatDecimal(collection.length);
    final rows = _rows([...other, ...scenes], 2).toList();
    final summary = Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${topics.length} topics  ·  $count words',
              style: style(13, 700, dim),
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.shuffle_rounded, size: 18),
            label: const Text('Play a mix'),
            onPressed: () => _startRound(c, collection, book),
          ),
          IconButton(
            tooltip: 'Picture settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _pictureSettings(c),
          ),
        ],
      ),
    );
    final filters = ColoredBox(
      color: paper,
      child: Padding(
        padding: const EdgeInsets.only(left: 20, bottom: 8),
        child: Row(
          children: [
            if (book.code == 'ko') ...[
              Tooltip(
                message: 'Browse topics',
                child: FilledButton.icon(
                  onPressed: () async {
                    final topic = await sheet<PictureTopic>(
                      c,
                      _TopicDirectory(book, seen, section),
                    );
                    if (topic != null && c.mounted) open(topic);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: teal,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.list_alt_rounded, size: 18),
                  label: const Text('Browse'),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: choices(sections, sections.indexOf(section), (i) {
                controller.jumpTo(0);
                setState(() => section = sections[i]);
              }),
            ),
          ],
        ),
      ),
    );
    return CustomScrollView(
      controller: controller,
      slivers: [
        SliverToBoxAdapter(child: summary),
        if (book.code == 'ko')
          PinnedHeaderSliver(child: filters)
        else
          SliverToBoxAdapter(child: filters),
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (scenes.isNotEmpty) ...[
                _Postcards(scenes, key: ValueKey(section), open: open),
                const SizedBox(height: 16),
              ],
              Padding(
                padding: side,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (section == sections.first && savedCount > 0) ...[
                      panel(
                        tap: () => go(c, const SavedPictures()),
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        color: mint,
                        border: false,
                        child: Row(
                          children: [
                            const Icon(Icons.bookmark_rounded, color: teal),
                            spacer,
                            Expanded(
                              child: Text(
                                'Saved pictures · $savedCount',
                                style: style(15, 800, teal),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 20,
                              color: teal,
                            ),
                          ],
                        ),
                      ),
                      gap,
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text('Collections', style: style(20, 800)),
                        ),
                        if (seenCount > 0)
                          Text('$seenCount seen', style: style(13, 700, dim)),
                      ],
                    ),
                    gap,
                  ],
                ),
              ),
            ],
          ),
        ),
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: _tiles([
                for (final t in rows[index])
                  _CollectionCover(
                    t,
                    seen: t.words.where((w) => seen.contains(w.key)).length,
                    onTap: () => open(t),
                  ),
              ], 2),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _TopicDirectory extends StatelessWidget {
  final PictureBook book;
  final Set<String> seen;
  final String section;
  const _TopicDirectory(this.book, this.seen, this.section);

  static const _icons = {
    'Food & drink': Icons.restaurant_rounded,
    'Health': Icons.favorite_border_rounded,
    'At home': Icons.home_outlined,
    'Out & about': Icons.storefront_outlined,
    'Leisure': Icons.park_outlined,
    'Getting around': Icons.directions_subway_outlined,
    'Errands': Icons.shopping_bag_outlined,
    'People': Icons.people_outline_rounded,
    'Work & study': Icons.work_outline_rounded,
    'Daily actions': Icons.wb_sunny_outlined,
  };

  @override
  Widget build(BuildContext c) {
    // Put the active filter first so its open topics are already in view.
    final groups = <String, List<PictureTopic>>{
      if (section != 'All topics') section: [],
    };
    for (final t in book.topics) {
      (groups[t.section] ??= []).add(t);
    }
    return Column(
      children: [
        heading('Browse topics', action: 'Close', tap: () => Navigator.pop(c)),
        gap,
        for (final group in groups.entries)
          Builder(
            key: ValueKey(group.key),
            builder:
                (row) => ExpansionTile(
                  initiallyExpanded: group.key == section,
                  expansionAnimationStyle: AnimationStyle.noAnimation,
                  onExpansionChanged: (open) async {
                    if (!open) return;
                    // Scroll once the newly revealed children contribute to the
                    // sheet's scroll extent, including at the end of the list.
                    await WidgetsBinding.instance.endOfFrame;
                    if (!row.mounted) return;
                    await Scrollable.ensureVisible(
                      row,
                      duration: const Duration(milliseconds: 230),
                      curve: Curves.easeOutCubic,
                    );
                  },
                  tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: circle(
                    _icons[group.key] ?? Icons.book_outlined,
                    size: 38,
                    bg: mint,
                  ),
                  title: Row(
                    children: [
                      Expanded(child: Text(group.key, style: style(16, 800))),
                      Text('${group.value.length}', style: style(14, 700, dim)),
                    ],
                  ),
                  children: [
                    for (final t in group.value)
                      ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 16,
                          right: 8,
                        ),
                        title: Text(t.title, style: style(15, 800)),
                        subtitle: Text(
                          t.localTitle,
                          style: native(app(c).course.first, 14, teal),
                        ),
                        trailing: Text(
                          '${t.words.where((w) => seen.contains(w.key)).length} / ${t.words.length}',
                          style: style(12, 700, dim),
                        ),
                        onTap: () => Navigator.pop(c, t),
                      ),
                  ],
                ),
          ),
      ],
    );
  }
}

Iterable<List<T>> _rows<T>(List<T> words, int columns) sync* {
  for (var i = 0; i < words.length; i += columns) {
    yield words.sublist(i, math.min(words.length, i + columns));
  }
}

Widget _tiles(List<Widget> items, int columns) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (int i = 0; i < columns; i++) ...[
        if (i > 0) spacer,
        Expanded(child: i < items.length ? items[i] : const SizedBox.shrink()),
      ],
    ],
  ),
);

class _CollectionCover extends StatelessWidget {
  final PictureTopic topic;
  final int seen;
  final VoidCallback onTap;
  const _CollectionCover(this.topic, {required this.seen, required this.onTap});
  @override
  Widget build(BuildContext c) {
    final w = topic.words;
    return panel(
      tap: onTap,
      radius: 18,
      color: Colors.white,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_scenes[topic.id] case final scene?)
            AspectRatio(aspectRatio: 1.95, child: _Backdrop(scene))
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 4),
              child: AspectRatio(
                aspectRatio: 2.12,
                child: Stack(
                  children: [
                    for (final (index, i) in [1, w.length ~/ 2, 0].indexed)
                      Align(
                        alignment: Alignment(
                          [-.99, .99, 0.0][index],
                          index == 2 ? .95 : -.7,
                        ),
                        child: FractionallySizedBox(
                          heightFactor: index == 2 ? .86 : .65,
                          child: PictureArt(w[i], small: true),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(topic.title, style: style(15, 800)),
                const SizedBox(height: 4),
                Text(
                  seen == 0 ? '${w.length} words' : '$seen of ${w.length} seen',
                  style: style(12, 700, seen == 0 ? dim : teal),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PictureTopicPage extends StatelessWidget {
  final PictureTopic topic;
  final PictureBook book;
  const _PictureTopicPage(this.topic, this.book);
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(topic.title),
      actions: [
        IconButton(
          tooltip: 'Picture settings',
          icon: const Icon(Icons.tune_rounded),
          onPressed: () => _pictureSettings(c),
        ),
      ],
    ),
    body: centered(_PictureGrid(topic.words, book, topic: topic)),
    bottomNavigationBar: const NowBar(),
  );
}

class _PictureGrid extends StatelessWidget {
  final List<PictureWord> words;
  final PictureBook book;
  final PictureTopic? topic;
  final bool results;
  final String searchTerm;
  const _PictureGrid(
    this.words,
    this.book, {
    super.key,
    this.topic,
    this.results = false,
    this.searchTerm = '',
  });
  @override
  Widget build(BuildContext c) {
    final lib = app(c), labels = lib.pictureLabels;
    final scene = _scenes[topic?.id];
    final input = lib.course.first;
    final matches =
        searchTerm.length < 2 || book.code != 'ko'
            ? <PictureTopic>[]
            : book.topics.where((t) => t.titled(searchTerm)).toList();
    return LayoutBuilder(
      builder: (c, size) {
        final scale = MediaQuery.textScalerOf(c).scale(16) / 16;
        final cols = (size.maxWidth / (scale > 1.35 ? 190 : 164)).floor().clamp(
          2,
          3,
        );
        final rows = (words.length / cols).ceil();
        return ListView.builder(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: rows + 1,
          itemBuilder: (context, row) {
            if (row == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (matches.isNotEmpty)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final match in matches)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                avatar: const Icon(
                                  Icons.collections_outlined,
                                  size: 18,
                                ),
                                label: Text(match.title),
                                onPressed: () {
                                  FocusScope.of(c).unfocus();
                                  go(c, _PictureTopicPage(match, book));
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (scene != null) ...[
                    _InteractiveScene(scene, topic!, book),
                    gap,
                  ],
                  if (topic case final t?) ...[
                    panel(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      color: mint,
                      border: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.localTitle, style: native(input, 18, teal)),
                          const SizedBox(height: 4),
                          Text(t.tip, style: style(14, 600, teal, 1.48)),
                          if (t.pattern case final pattern?) ...[
                            gap,
                            _SwapButton(pattern),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${words.length} ${words.length == 1 ? "picture" : "pictures"}',
                          style: style(13, 700, dim),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _startRound(c, words, book),
                        icon: const Icon(Icons.touch_app_outlined, size: 18),
                        label: const Text('Find it'),
                      ),
                      IconButton(
                        tooltip: labels ? 'Hide labels' : 'Show labels',
                        onPressed: () => lib.change('pictureLabels', !labels),
                        icon: Icon(
                          labels
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                      if (results)
                        IconButton(
                          tooltip: 'Picture settings',
                          onPressed: () => _pictureSettings(c),
                          icon: const Icon(Icons.tune_rounded),
                        ),
                    ],
                  ),
                ],
              );
            }
            final first = (row - 1) * cols;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _tiles([
                for (
                  int i = first;
                  i < math.min(words.length, first + cols);
                  i++
                )
                  _PictureTile(
                    words[i],
                    showTopic: results,
                    onTap: () => _openCard(c, words, i, hide: !labels),
                  ),
              ], cols),
            );
          },
        );
      },
    );
  }
}

class _PictureTile extends StatelessWidget {
  final PictureWord word;
  final bool showTopic;
  final VoidCallback onTap;
  const _PictureTile(this.word, {required this.showTopic, required this.onTap});
  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    return Semantics(
      label: lib.pictureLabels ? null : word.english,
      button: true,
      child: panel(
        radius: 18,
        color: Colors.white,
        padding: EdgeInsets.zero,
        tap: onTap,
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(9, 14, 9, 14),
              child: Column(
                children: [
                  FractionallySizedBox(
                    widthFactor: .73,
                    child: PictureArt(word, small: true),
                  ),
                  if (lib.pictureLabels) ...[
                    const SizedBox(height: 8),
                    Text(
                      word.word,
                      textAlign: TextAlign.center,
                      style: native(lib.course.first, 17),
                    ),
                    if (lib.showPictureReading)
                      Text(
                        word.reading,
                        textAlign: TextAlign.center,
                        style: style(13, 700, teal),
                      ),
                    if (lib.setting('pictureEnglish'))
                      Text(
                        word.english,
                        textAlign: TextAlign.center,
                        style: style(14, 600, dim),
                      ),
                    if (showTopic) ...[
                      const SizedBox(height: 6),
                      Text(
                        word.topic.title,
                        textAlign: TextAlign.center,
                        style: style(11, 700, clay),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (lib.saved.contains(word.key))
              const Positioned(
                top: 4,
                right: 6,
                child: Icon(Icons.bookmark_rounded, color: clay, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}
