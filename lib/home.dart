part of 'main.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  void select(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) select(0);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: centered(
            IndexedStack(
              key: ValueKey(lib.track),
              index: tab,
              children: [
                Today(select),
                const Lessons(),
                const Explore(),
                const You(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NowBar(hideCurrentDownload: tab == 0),
            const Divider(),
            NavigationBar(
              height: 69,
              selectedIndex: tab,
              onDestinationSelected: select,
              indicatorColor: mint,
              backgroundColor: cream,
              elevation: 0,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.wb_sunny_outlined),
                  selectedIcon: Icon(Icons.wb_sunny_rounded, color: teal),
                  label: 'Today',
                ),
                NavigationDestination(
                  icon: Icon(Icons.headphones_outlined),
                  selectedIcon: Icon(Icons.headphones_rounded, color: teal),
                  label: 'Lessons',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_stories_outlined),
                  selectedIcon: Icon(Icons.auto_stories_rounded, color: teal),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded, color: teal),
                  label: 'You',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class NowBar extends StatelessWidget {
  final bool hideCurrentDownload;
  const NowBar({super.key, this.hideCurrentDownload = false});
  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    return live(p, () {
      final l = p.current;
      final down = lib.byId[p.downloadId];
      if (l == null || !p.active) {
        if (down == null || hideCurrentDownload && down.id == lib.next.id) {
          return const SizedBox.shrink();
        }
        return Material(
          color: mint,
          child: InkWell(
            onTap: () => openLesson(c, down),
            child: Padding(
              padding: side,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      down.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style(14, 800),
                    ),
                  ),
                  spacer,
                  Expanded(child: transfer(p, down)),
                ],
              ),
            ),
          ),
        );
      }
      return Material(
        color: teal,
        child: InkWell(
          onTap: () => openLesson(c, l, mode: p.mode),
          child: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 18),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.title,
                              style: style(15, 800, cream),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${clock(p.positionMs)} · ${p.mode.label}',
                              style: style(12, 600, mint),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => p.jump(-5000),
                      tooltip: 'Back 5 seconds',
                      icon: const Icon(Icons.replay_5_rounded, color: cream),
                    ),
                    IconButton(
                      onPressed: p.playing ? p.pause : p.resume,
                      tooltip: p.playing ? 'Pause' : 'Play',
                      icon: Icon(
                        p.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: cream,
                        size: 30,
                      ),
                    ),
                    IconButton(
                      onPressed: p.stop,
                      tooltip: 'Close player',
                      icon: const Icon(Icons.close_rounded, color: cream),
                    ),
                  ],
                ),
                LinearProgressIndicator(
                  value: p.positionMs / math.max(1, p.durationMs),
                  color: sun,
                  backgroundColor: teal,
                  minHeight: 3,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class Today extends StatelessWidget {
  final ValueChanged<int> select;
  const Today(this.select, {super.key});
  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Brand())),
            spacer,
            CourseButton(),
          ],
        ),
        const SizedBox(height: 5),
        Text('A little more at home, every day.', style: style(15, 600, dim)),
        space,
        live(p, () {
          final l = lib.next;
          final b = p.bookmark(l);
          final started = b.positionMs > 0 && !b.completed;
          final isPlaying = p.activeFor(l, Mode.guided) && p.playing;
          void listen() {
            openLesson(c, l);
            p.play(l);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              panel(
                padding: EdgeInsets.zero,
                border: false,
                tap: () => openLesson(c, l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      children: [
                        City(l.track, ratio: 2.22),
                        Positioned(
                          top: 14,
                          left: 14,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: cream,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 12,
                              ),
                              child: Text(
                                '${location(l.track)}  ·  ${cityName(l.track)}',
                                style: style(13, 800),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: label(
                                  'Lesson ${two(l.number)}   /   ${started ? 'Continue' : '30 min'}',
                                ),
                              ),
                              lessonMenu(c, l),
                            ],
                          ),
                          Text(l.title, style: style(26, 800, ink, 1.18)),
                          const SizedBox(height: 8),
                          Text(l.outcome, style: style(15, 500, dim, 1.48)),
                          const SizedBox(height: 18),
                          if (started) ...[progress(b.fraction), gap],
                          if (p.installed(l))
                            FilledButton.icon(
                              onPressed: isPlaying ? p.pause : listen,
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 26,
                              ),
                              label: Text(
                                isPlaying
                                    ? 'Pause'
                                    : started
                                    ? 'Resume at ${clock(b.positionMs)}'
                                    : b.completed
                                    ? 'Listen again'
                                    : 'Start listening',
                              ),
                            )
                          else
                            downloadButton(c, l, then: listen),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                child: TextButton.icon(
                                  onPressed: () => go(c, Explore(lesson: l)),
                                  icon: const Icon(
                                    Icons.menu_book_rounded,
                                    size: 19,
                                  ),
                                  label: const Text('Read'),
                                ),
                              ),
                              Container(height: 20, width: 1, color: line),
                              Expanded(
                                child: TextButton.icon(
                                  onPressed: () => go(c, Practice(l)),
                                  icon: const Icon(
                                    Icons.forum_outlined,
                                    size: 19,
                                  ),
                                  label: const Text('Practise'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (l.nextLevel != null &&
                  lib.done(l.track) == lib.course.length) ...[
                gap,
                nextCourse(c, lib, l.nextLevel!),
              ],
              const SizedBox(height: 14),
              heading(
                'A few minutes?',
                action: 'All lessons',
                tap: () => select(1),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final mode in [Mode.rehearsal, Mode.review]) ...[
                    if (mode == Mode.review) spacer,
                    Expanded(
                      child: panel(
                        border: false,
                        tap: () => openLesson(c, l, mode: mode),
                        color: mode == Mode.review ? peach : mint,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  mode == Mode.review
                                      ? Icons.refresh_rounded
                                      : Icons.record_voice_over_outlined,
                                  color: mode == Mode.review ? clay : teal,
                                ),
                                const Spacer(),
                                Text(
                                  clock(p.session(l, mode).durationMs),
                                  style: style(13, 700, dim),
                                ),
                              ],
                            ),
                            gap,
                            Text(
                              mode == Mode.review
                                  ? 'Quick review'
                                  : 'Take a role',
                              style: style(16, 800),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              space,
              dailyLine(c, l),
            ],
          );
        }),
      ],
    );
  }

  Widget dailyLine(BuildContext c, Lesson l) {
    final lib = app(c);
    final lines =
        lib.course
            .where((a) => a.number <= l.number)
            .expand(
              (a) => a.references
                  .where(
                    (r) => r['kind'] == 'sentence' && r['reviewLesson'] == null,
                  )
                  .map((r) => (a, r)),
            )
            .toList();
    final (lesson, r) =
        lines[(DateTime.now().millisecondsSinceEpoch ~/ 86400000) %
            lines.length];
    final saved = cards(lib, onlySaved: true);
    final due = saved.where((e) => lib.due(refKey(e.$1, e.$2))).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (due.isNotEmpty) ...[
          panel(
            tap: () => go(c, Deck(due)),
            child: Row(
              children: [
                circle(Icons.bookmark_rounded, bg: peach, fg: clay),
                spacer,
                Expanded(
                  child: Text(
                    'Review saved lines (${due.length})',
                    style: style(16, 800),
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded),
              ],
            ),
          ),
          space,
        ],
        Text('A line for today', style: style(20, 800)),
        gap,
        ReferenceCard(lesson, r),
      ],
    );
  }
}

class Lessons extends StatefulWidget {
  const Lessons({super.key});
  @override
  State<Lessons> createState() => _LessonsState();
}

class _LessonsState extends State<Lessons> {
  String query = '';
  int filter = 0;
  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    return Column(
      children: [
        topTitle(c, 'Lessons'),
        Padding(
          padding: side,
          child: SearchBox(
            'Find a place, word or situation',
            (v) => setState(() => query = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 0, 6),
          child: choices(
            ['All', 'In progress', 'Offline', 'Finished'],
            filter,
            (v) => setState(() => filter = v),
          ),
        ),
        Expanded(
          child: live(p, () {
            final list =
                lib.course.where((l) {
                  final b = p.bookmark(l);
                  return l.matches(query) &&
                      switch (filter) {
                        1 => b.positionMs > 0 && !b.completed,
                        2 => p.installed(l),
                        3 => b.completed,
                        _ => true,
                      };
                }).toList();
            if (list.isEmpty) {
              return ListView(
                children: [
                  empty(
                    Icons.headphones_outlined,
                    'No lessons here yet',
                    query.isNotEmpty
                        ? 'Try a shorter search.'
                        : 'Switch to All to find a conversation.',
                  ),
                ],
              );
            }
            return ListView.separated(
              key: ValueKey('$filter$query'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
              itemCount: list.length + 1,
              separatorBuilder: (_, _) => gap,
              itemBuilder: (c, i) {
                if (i == 0) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      alignment: Alignment.bottomLeft,
                      children: [
                        City(lib.track, ratio: 3.2),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 26, 16, 13),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.transparent, Color(0xC6102929)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                          child: Text(
                            '${location(lib.track)}   ·   ${lib.done(lib.track)} of ${lib.course.length} complete',
                            style: style(16, 800, cream),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final l = list[i - 1], b = p.bookmark(l);
                return panel(
                  tap: () => openLesson(c, l),
                  padding: const EdgeInsets.fromLTRB(14, 15, 6, 15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 33,
                        child:
                            b.completed
                                ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: teal,
                                )
                                : Text(
                                  two(l.number),
                                  style: style(17, 800, clay),
                                ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.title, style: style(17, 800)),
                            const SizedBox(height: 5),
                            Text(l.outcome, style: style(13, 500, dim, 1.45)),
                            if (p.downloading(l))
                              transfer(p, l)
                            else ...[
                              gap,
                              if (b.positionMs > 0 && !b.completed) ...[
                                progress(b.fraction),
                                const SizedBox(height: 6),
                              ],
                              Text(
                                '${b.completed
                                    ? "Complete"
                                    : b.positionMs > 0
                                    ? "Resume · ${clock(b.positionMs)}"
                                    : "30 min"}  ·  ${p.installed(l)
                                    ? "Offline"
                                    : p.needsUpdate(l)
                                    ? "Update audio"
                                    : mb(l.downloadBytes)}',
                                style: style(12, 700, teal),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (p.installed(l))
                        lessonMenu(c, l)
                      else if (!p.downloading(l))
                        _getAudio(p, l),
                    ],
                  ),
                );
              },
            );
          }),
        ),
      ],
    );
  }
}

class You extends StatelessWidget {
  const You({super.key});
  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    final saved = lib.saved.where(
      (key) => lib.byId[key.split('/').first]?.track == lib.track,
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        topTitle(c, 'You'),
        Padding(
          padding: side,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              live(
                p,
                () => panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label(levelName(lib.track)),
                      gap,
                      Text(
                        '${lib.done(lib.track)} of ${lib.course.length} lessons',
                        style: style(23, 800),
                      ),
                      gap,
                      progress(
                        lib.done(lib.track) / lib.course.length,
                        height: 8,
                      ),
                      gap,
                      Text(
                        '${lib.course.expand((l) => l.practice).where((r) => lib.passed.contains(r['id'])).length} practice turns complete',
                        style: style(14, 600, dim),
                      ),
                    ],
                  ),
                ),
              ),
              gap,
              panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      onTap: () => go(c, const Explore(savedFirst: true)),
                      leading: const Icon(Icons.bookmarks_outlined),
                      title: const Text('Saved lines'),
                      trailing: Text(
                        '${saved.length}  ›',
                        style: style(16, 800, teal),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      onTap: () => go(c, const SavedPictures()),
                      leading: const Icon(Icons.collections_bookmark_outlined),
                      title: const Text('Saved pictures'),
                      trailing: Text(
                        '${lib.saved.where((s) => s.startsWith("picture/${languageCode(lib.track)}/")).length}  ›',
                        style: style(16, 800, teal),
                      ),
                    ),
                    const Divider(),
                    live(p, () {
                      final offline = lib.all.where(p.hasAudio);
                      return ListTile(
                        onTap: () => go(c, const StoragePage()),
                        leading: const Icon(Icons.download_done_rounded),
                        title: const Text('Downloads'),
                        subtitle: Text(
                          'All courses · ${mb(offline.fold<int>(0, (n, l) => n + p.storedBytes(l)))}',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                      );
                    }),
                    const Divider(),
                    ListTile(
                      onTap: () => chooseCourse(c),
                      leading: const Icon(Icons.language_rounded),
                      title: const Text('Switch course'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
              space,
              Text('While learning', style: style(20, 800)),
              gap,
              panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ...settings(c, lib.track),
                    const Divider(),
                    live(
                      p,
                      () => ListTile(
                        title: const Text('Listening speed'),
                        trailing: Text(
                          speedText(p.speed),
                          style: style(16, 800, teal),
                        ),
                        onTap: () => speedMenu(c),
                      ),
                    ),
                  ],
                ),
              ),
              space,
              Center(
                child: Column(
                  children: [
                    const Brand(),
                    Text('馴染み   ·   1.6.0', style: style(13, 600, dim)),
                    TextButton(
                      onPressed: () => visit(c, 'https://www.gapp.in'),
                      child: const Text('Made by gapp  ↗'),
                    ),
                    Text(
                      'A little more at home, every day.',
                      style: style(14, 600, dim),
                    ),
                    gap,
                    TextButton(
                      onPressed:
                          () => showLicensePage(
                            context: c,
                            applicationName: 'Najimi',
                            applicationVersion: '1.6.0',
                          ),
                      child: const Text('Open source licences'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

List<Widget> settings(BuildContext c, String track) {
  final lib = app(c);
  return [
    for (final (key, name) in [
      ('captions', 'Live captions'),
      if (readingHelp(track) case final option?) option,
      ('meaning', 'English meanings'),
    ])
      SwitchListTile(
        title: Text(name, style: style(15, 700)),
        value: lib.setting(key),
        onChanged: (v) => lib.change(key, v),
      ),
  ];
}

Widget _getAudio(Player p, Lesson l) {
  final update = p.needsUpdate(l);
  return IconButton(
    tooltip: '${update ? "Update" : "Download"} lesson ${l.number}',
    onPressed: p.downloadId.isEmpty ? () => p.download(l) : null,
    icon: Icon(
      update ? Icons.system_update_alt_rounded : Icons.download_rounded,
    ),
  );
}

class StoragePage extends StatelessWidget {
  const StoragePage({super.key});
  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: centered(
        live(p, () {
          final offline = lib.all.where(p.hasAudio).toList();
          return ListView(
            padding: side,
            children: [
              gap,
              Text(
                'Removing audio keeps your progress, notes and saved lines on this phone.',
                style: style(15, 600, dim),
              ),
              space,
              if (offline.isEmpty)
                empty(
                  Icons.download_outlined,
                  'No downloads',
                  'Get an individual lesson from Lessons. All written material is already here.',
                ),
              for (final l in offline)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.title),
                  subtitle:
                      p.downloading(l)
                          ? transfer(p, l)
                          : Text(
                            '${levelName(l.track)} · ${mb(p.storedBytes(l))}'
                            '${p.needsUpdate(l) ? "\nUpdate for new voices" : ""}',
                          ),
                  onTap: () => openLesson(c, l),
                  trailing:
                      p.downloading(l)
                          ? null
                          : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (p.needsUpdate(l)) _getAudio(p, l),
                              IconButton(
                                tooltip: 'Remove audio',
                                icon: const Icon(Icons.delete_outline_rounded),
                                onPressed: () => removeAudio(c, l),
                              ),
                            ],
                          ),
                ),
            ],
          );
        }),
      ),
    );
  }
}
