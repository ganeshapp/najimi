part of 'main.dart';

void speedMenu(BuildContext c) {
  final p = app(c).player;
  sheet(
    c,
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Listening speed', style: style(23, 800)),
        gap,
        Text(
          'This also changes the time you have to reply.',
          style: style(14, 600, dim),
        ),
        gap,
        for (final x in [.65, .8, .9, 1.0, 1.1, 1.25, 1.5])
          ListTile(
            title: Text(x == 1 ? '1×   Original' : speedText(x)),
            trailing:
                x == p.speed
                    ? const Icon(Icons.check_rounded, color: teal)
                    : null,
            onTap: () {
              p.setSpeed(x);
              Navigator.pop(c);
            },
          ),
      ],
    ),
  );
}

String modeName(Mode m) => switch (m) {
  Mode.guided => 'Lesson',
  Mode.rehearsal => 'Take a role',
  Mode.review => 'Review',
};
String modeInfo(Mode m, Lesson l) => switch (m) {
  Mode.guided => l.outcome,
  Mode.rehearsal =>
    'Hear one side of the conversation. Use the pause to reply before the other person speaks.',
  Mode.review =>
    'Answer from memory before you hear the model. Listen for phrases from earlier conversations.',
};

class LessonPage extends StatefulWidget {
  final Lesson lesson;
  final Mode initial;
  final int? cue;
  const LessonPage(
    this.lesson, {
    super.key,
    this.initial = Mode.guided,
    this.cue,
  });
  @override
  State<LessonPage> createState() => _LessonState();
}

class _LessonState extends State<LessonPage> {
  late Mode mode = widget.initial;
  late int? cue = widget.cue;
  int? drag;
  Lesson get l => widget.lesson;
  void select(Mode m) {
    if (m == mode) return;
    final p = app(context).player;
    if (p.activeFor(l, mode) && p.playing) p.pause();
    setState(() {
      mode = m;
      cue = drag = null;
    });
  }

  void play(Player p, [int? at]) {
    if (p.preparing) return;
    final pos = at ?? cue;
    setState(() => cue = drag = null);
    if (p.activeFor(l, mode) && pos != null) {
      p.seek(pos).then((_) {
        if (!p.playing) p.resume();
      });
    } else {
      p.play(l, mode: mode, fromMs: pos);
    }
  }

  void seek(Player p, int pos) {
    if (p.activeFor(l, mode)) {
      p.seek(pos);
    } else {
      setState(() => cue = pos);
    }
  }

  void chapters(Player p, Session s, int pos) {
    final active = s.chapters.lastWhere(
      (a) => a['startMs'] <= pos,
      orElse: () => s.chapters.first,
    );
    sheet(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Chapters', style: style(24, 800)),
          gap,
          for (final ch in s.chapters)
            ListTile(
              selected: ch == active,
              leading: Text(
                clock(ch['startMs']),
                style: style(13, 700, ch == active ? clay : dim),
              ),
              title: Text(ch['title'], style: style(15, 700)),
              trailing: const Icon(Icons.play_arrow_rounded),
              onTap: () {
                Navigator.pop(context);
                if (p.installed(l)) {
                  play(p, ch['startMs']);
                } else {
                  seek(p, ch['startMs']);
                }
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c), p = lib.player;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${levelName(l.track)} · ${two(l.number)}',
          style: style(16, 800),
        ),
        actions: [
          IconButton(
            tooltip: 'Reading settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => readingSettings(c, l.track),
          ),
          lessonMenu(c, l),
        ],
      ),
      body: SafeArea(
        child: centered(
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 32),
            children: [
              Text(l.title, style: style(27, 800)),
              gap,
              Row(
                children: [
                  for (final m in Mode.values) ...[
                    if (m != Mode.guided) const SizedBox(width: 6),
                    Expanded(
                      flex: m == Mode.rehearsal ? 12 : 10,
                      child: Semantics(
                        selected: m == mode,
                        child: panel(
                          tap: () => select(m),
                          radius: 14,
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 3,
                          ),
                          color: m == mode ? teal : cream,
                          border: false,
                          child: Column(
                            children: [
                              Text(
                                modeName(m),
                                style: style(13, 800, m == mode ? cream : ink),
                                textAlign: TextAlign.center,
                              ),
                              Text(
                                clock(p.session(l, m).durationMs),
                                style: style(12, 600, m == mode ? mint : dim),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              gap,
              live(p, () => playerBox(c, lib, p)),
              space,
              Text('Inside this lesson', style: style(19, 800)),
              gap,
              panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.menu_book_rounded, color: teal),
                      title: Text('Read & look up', style: style(16, 800)),
                      subtitle: const Text('Sentences, words and grammar'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => go(c, Explore(lesson: l)),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.forum_outlined, color: teal),
                      title: Text('Practise a reply', style: style(16, 800)),
                      subtitle: Text(
                        '${l.practice.where((q) => lib.passed.contains(q['id'])).length} of ${l.practice.length} complete',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => go(c, Practice(l)),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.style_outlined, color: teal),
                      title: Text(
                        'Swipe through the lines',
                        style: style(16, 800),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap:
                          () => go(
                            c,
                            Deck(
                              cards(lib, lesson: l)
                                  .where((a) => a.$2['kind'] == 'sentence')
                                  .toList(),
                              review: false,
                            ),
                          ),
                    ),
                  ],
                ),
              ),
              if (l.number == 30 && l.nextLevel != null) ...[
                space,
                nextCourse(c, lib, l.nextLevel!),
              ],
              if (l.previous.isNotEmpty) ...[
                space,
                Text('You’ll hear these again', style: style(18, 800)),
                gap,
                for (final id in l.previous.reversed)
                  if (lib.byId[id] case final Lesson item)
                    ListTile(
                      onTap: () => openLesson(c, item),
                      leading: Text(
                        two(item.number),
                        style: style(15, 800, clay),
                      ),
                      title: Text(item.title),
                      subtitle:
                          item.track == l.track
                              ? null
                              : Text(levelName(item.track)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
              ],
              gap,
              live(
                p,
                () =>
                    p.hasAudio(l) && !p.downloading(l)
                        ? TextButton.icon(
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: Text('Remove audio · ${mb(p.storedBytes(l))}'),
                          onPressed: () => removeAudio(c, l),
                        )
                        : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: live(
        p,
        () =>
            p.active && !p.activeFor(l, mode)
                ? const NowBar()
                : const SizedBox.shrink(),
      ),
    );
  }

  Widget playerBox(BuildContext c, Library lib, Player p) {
    final active = p.activeFor(l, mode);
    final playing = active && p.playing;
    final s = p.session(l, mode);
    final b = p.bookmark(l, mode);
    final pos =
        drag ??
        cue ??
        (active
            ? p.positionMs
            : b.completed
            ? 0
            : b.positionMs);
    final duration = s.durationMs;
    final chapter = s.chapters.lastWhere(
      (ch) => ch['startMs'] <= pos,
      orElse: () => s.chapters.first,
    );
    final downloaded = p.installed(l);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active && lib.setting('captions') && p.step != null)
          liveCaption(c, lib, p, s.timeline[s.indexAt(pos)])
        else
          panel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                City(l.track, ratio: active ? 3.1 : 2.55),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (active)
                        turn(p)
                      else if (b.completed && cue == null) ...[
                        label('Completed  ·  Play again'),
                        gap,
                      ],
                      if (!active)
                        Text(modeInfo(mode, l), style: style(15, 600, ink, 1.5))
                      else
                        Text(chapter['title'], style: style(17, 700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (downloaded) ...[
          SliderTheme(
            data: SliderTheme.of(c).copyWith(
              trackHeight: 5,
              activeTrackColor: teal,
              inactiveTrackColor: line,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(
              value: pos.toDouble().clamp(0.0, duration.toDouble()),
              max: duration.toDouble(),
              semanticFormatterCallback: (v) => clock(v.round()),
              onChanged: (value) => setState(() => drag = value.round()),
              onChangeEnd: (v) {
                setState(() => drag = null);
                seek(p, v.round());
              },
            ),
          ),
          Row(
            children: [
              Text(clock(pos), style: style(13, 700, dim)),
              const Spacer(),
              if (!active && pos > 0)
                Text('Ready to resume', style: style(12, 700, teal)),
              const Spacer(),
              Text(clock(duration), style: style(13, 700, dim)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Back 5 seconds',
                iconSize: 34,
                icon: const Icon(Icons.replay_5_rounded),
                onPressed:
                    () =>
                        active
                            ? p.jump(-5000)
                            : seek(p, math.max(0, pos - 5000)),
              ),
              IconButton.filled(
                tooltip: playing ? 'Pause' : 'Play',
                style: IconButton.styleFrom(
                  backgroundColor: teal,
                  foregroundColor: cream,
                  fixedSize: const Size.square(72),
                ),
                iconSize: 43,
                onPressed:
                    p.preparing
                        ? null
                        : playing
                        ? p.pause
                        : () => play(p),
                icon:
                    p.preparing
                        ? const CircularProgressIndicator()
                        : Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: cream,
                        ),
              ),
              IconButton(
                tooltip: 'Forward 5 seconds',
                iconSize: 34,
                icon: const Icon(Icons.forward_5_rounded),
                onPressed:
                    () =>
                        active
                            ? p.jump(5000)
                            : seek(p, math.min(duration - 1, pos + 5000)),
              ),
            ],
          ),
        ] else ...[
          gap,
          downloadButton(c, l, then: () => play(p)),
          const SizedBox(height: 7),
          Text(
            cue != null
                ? 'Start at ${clock(cue!)}'
                : p.needsUpdate(l)
                ? 'New voices for this lesson. Your place and saved lines will carry over.'
                : 'One download unlocks all three modes and examples.',
            style: style(13, 600, dim),
            textAlign: TextAlign.center,
          ),
        ],
        gap,
        Row(
          children: [
            Expanded(
              child: TextButton.icon(
                onPressed: () => chapters(p, s, pos),
                icon: const Icon(Icons.format_list_bulleted_rounded, size: 18),
                label: const Text('Chapters'),
              ),
            ),
            TextButton(
              onPressed: () => speedMenu(c),
              child: Text(speedText(p.speed)),
            ),
            IconButton(
              tooltip: 'Repeat this line',
              onPressed: active ? p.repeatPart : null,
              icon: const Icon(Icons.repeat_one_rounded),
            ),
            IconButton(
              tooltip:
                  lib.setting('captions') ? 'Hide captions' : 'Show captions',
              onPressed: () => lib.change('captions', !lib.setting('captions')),
              icon: Icon(
                lib.setting('captions')
                    ? Icons.closed_caption_rounded
                    : Icons.closed_caption_off_outlined,
              ),
            ),
          ],
        ),
        if (downloaded && pos > 0)
          TextButton(
            onPressed: () => play(p, 0),
            child: const Text('Start over'),
          ),
      ],
    );
  }

  Widget turn(Player p) {
    final respond = p.step?['role'] == 'respond' || p.step?['role'] == 'prompt';
    return Row(
      children: [
        Expanded(
          child: label(
            p.yourTurn
                ? respond
                    ? 'Your turn  ·  Reply'
                    : 'Your turn  ·  Repeat'
                : p.step?['label'] ?? 'Listen',
            p.yourTurn ? clay : teal,
          ),
        ),
        if (p.yourTurn)
          Text(
            '${(p.remainingMs / 1000 / p.speed).ceil()}s',
            style: style(15, 800, clay),
          ),
      ],
    );
  }

  Widget liveCaption(BuildContext c, Library lib, Player p, RowData e) {
    final ref = l.byId[e['refId']];
    final en = e['language'] == 'en';
    // Reserve two more lines for rōmaji, including during the guide's
    // turn, so the transport controls stay put as the language changes.
    final fullJapanese =
        l.code == 'ja' && lib.showReading(l) && lib.setting('meaning');
    final height = fullJapanese ? 250.0 : 193.0;
    return panel(
      color: p.yourTurn ? peach : cream,
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 18),
      tap:
          ref == null
              ? null
              : () {
                if (p.playing) p.pause();
                reference(c, l, ref);
              },
      child: SizedBox(
        height: MediaQuery.textScalerOf(
          c,
        ).scale(height).clamp(height, fullJapanese ? 332 : 275),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(child: turn(p)),
                if (ref != null) star(c, l, ref),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: LayoutBuilder(
                builder:
                    (context, box) => SingleChildScrollView(
                      key: ValueKey(e['startMs']),
                      primary: false,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              e['text'],
                              style:
                                  en ? style(18, 600, ink, 1.5) : native(l, 24),
                            ),
                            if (ref != null && lib.showReading(l)) ...[
                              const SizedBox(height: 5),
                              Text(ref['py'], style: style(17, 700, teal)),
                            ],
                            if (!en && lib.setting('meaning')) ...[
                              gap,
                              Text(e['english'], style: style(16, 600, dim)),
                            ],
                          ],
                        ),
                      ),
                    ),
              ),
            ),
            if (p.yourTurn) ...[
              const SizedBox(height: 6),
              progress(
                (p.remainingMs /
                    math.max(
                      1,
                      (e['endMs'] as int) - (e['speechEndMs'] as int),
                    )),
                color: clay,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget nextCourse(BuildContext context, Library lib, String t) {
  final upcoming = lib.courses[t]!.first;
  return panel(
    tap: () {
      lib.choose(t);
      openLesson(context, upcoming);
    },
    color: mint,
    border: false,
    child: Row(
      children: [
        SizedBox(
          width: 64,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: City(t, ratio: 1),
          ),
        ),
        spacer,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label('Next  ·  ${levelName(t)}', teal),
              Text(storyName(t), style: style(17, 800)),
              Text(
                '${location(t)}  ·  ${upcoming.title}',
                style: style(13, 600, dim),
              ),
            ],
          ),
        ),
        const Icon(Icons.arrow_forward_rounded, color: teal),
      ],
    ),
  );
}
