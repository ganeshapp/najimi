part of 'main.dart';

void _openCard(
  BuildContext c,
  List<PictureWord> words,
  int index, {
  bool hide = false,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  app(c).openPicture(words[index]);
  go(c, _PictureCards(words, index, hide));
}

Widget _savePicture(BuildContext c, PictureWord word) {
  final lib = app(c);
  final marked = lib.saved.contains(word.key);
  return IconButton(
    tooltip: marked ? 'Remove saved picture' : 'Save picture',
    icon: Icon(
      marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
      color: marked ? clay : ink,
    ),
    onPressed: () => lib.mark(word.key),
  );
}

class _PictureCards extends StatefulWidget {
  final List<PictureWord> words;
  final int start;
  final bool hide;
  const _PictureCards(this.words, this.start, this.hide);
  @override
  State<_PictureCards> createState() => _PictureCardsState();
}

class _PictureCardsState extends State<_PictureCards> {
  late final pages = PageController(initialPage: widget.start);
  late int index = widget.start;
  late final revealed = {index};
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void advance(int direction) {
    pages.animateToPage(
      index + direction,
      duration: const Duration(milliseconds: 245),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext c) {
    final words = widget.words;
    final w = words[index];
    final lib = app(c);
    return Scaffold(
      appBar: AppBar(
        title: Text(w.topic.title),
        actions: [
          _savePicture(c, w),
          IconButton(
            tooltip: 'Picture settings',
            onPressed: () => _pictureSettings(c),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: centered(
        Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: pages,
                itemCount: words.length,
                onPageChanged: (i) {
                  setState(() => index = i);
                  if (!widget.hide || revealed.contains(i)) {
                    lib.openPicture(words[i]);
                  }
                },
                itemBuilder: (c, i) {
                  final item = words[i];
                  final visible = !widget.hide || revealed.contains(i);
                  void reveal() {
                    setState(() => revealed.add(i));
                    lib.openPicture(item);
                    HapticFeedback.selectionClick();
                  }

                  return ListView(
                    key: ValueKey(item.key),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                    children: [
                      panel(
                        color: Colors.white,
                        tap: visible ? null : reveal,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: SizedBox.square(
                                dimension: (MediaQuery.sizeOf(c).height * .27)
                                    .clamp(144.0, 250.0),
                                child: Semantics(
                                  label: item.english,
                                  image: true,
                                  child: PictureArt(item),
                                ),
                              ),
                            ),
                            gap,
                            if (visible) ...[
                              SelectableText(
                                item.word,
                                textAlign: TextAlign.center,
                                style: native(lib.course.first, 29),
                              ),
                              if (item.kana.isNotEmpty &&
                                  normalized(item.word) !=
                                      normalized(item.kana))
                                Text(
                                  item.kana,
                                  textAlign: TextAlign.center,
                                  style: native(lib.course.first, 16, dim),
                                ),
                              if (lib.showPictureReading)
                                Text(
                                  item.reading,
                                  textAlign: TextAlign.center,
                                  style: style(17, 700, teal),
                                ),
                              const SizedBox(height: 5),
                              Text(
                                item.english,
                                textAlign: TextAlign.center,
                                style: style(19, 700, dim),
                              ),
                            ] else
                              FilledButton.icon(
                                onPressed: reveal,
                                icon: const Icon(Icons.visibility_outlined),
                                label: const Text('Show word'),
                              ),
                          ],
                        ),
                      ),
                      if (visible) ...[
                        gap,
                        _Example(item),
                        if (item.topic.pattern case final p?) ...[
                          if (p.options.containsKey(item)) ...[
                            gap,
                            _SwapButton(p, initial: item),
                          ],
                        ],
                      ],
                    ],
                  );
                },
              ),
            ),
            if (words.length > 1)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Previous picture',
                        onPressed: index > 0 ? () => advance(-1) : null,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      spacer,
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '${index + 1} of ${words.length}',
                              style: style(13, 800, teal),
                            ),
                            const SizedBox(height: 6),
                            progress((index + 1) / words.length),
                          ],
                        ),
                      ),
                      spacer,
                      IconButton.filled(
                        tooltip:
                            index == words.length - 1
                                ? 'Back to pictures'
                                : 'Next picture',
                        onPressed:
                            () =>
                                index == words.length - 1
                                    ? Navigator.pop(c)
                                    : advance(1),
                        icon: Icon(
                          index == words.length - 1
                              ? Icons.done_rounded
                              : Icons.arrow_forward_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: const NowBar(),
    );
  }
}

class _Example extends StatelessWidget {
  final PictureWord word;
  const _Example(this.word);
  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    return panel(
      color: mint,
      border: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label('In conversation', teal),
          const SizedBox(height: 6),
          _highlighted(c, word, word.example),
          if (lib.showPictureReading && word.pronunciation.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(word.pronunciation, style: style(15, 600, teal, 1.5)),
          ],
          const SizedBox(height: 8),
          Text(word.translation, style: style(16, 600, ink, 1.45)),
        ],
      ),
    );
  }
}

void _startRound(
  BuildContext context,
  List<PictureWord> source,
  PictureBook book,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  go(context, _FindPictures(source, book));
}

class _FindPictures extends StatefulWidget {
  final List<PictureWord> source;
  final PictureBook book;
  const _FindPictures(this.source, this.book);
  @override
  State<_FindPictures> createState() => _FindPicturesState();
}

class _FindPicturesState extends State<_FindPictures> {
  List<PictureWord> words = [], options = [];
  final missed = <PictureWord>[];
  PictureWord? choice;
  int index = 0;
  bool hint = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (words.isEmpty) begin(widget.source);
  }

  void begin(List<PictureWord> list) {
    words = pictureRound(list, app(context).recall);
    index = 0;
    missed.clear();
    nextQuestion();
  }

  void nextQuestion() {
    choice = null;
    hint = false;
    if (index >= words.length) return;
    final target = words[index];
    final pool = widget.source.length >= 4 ? widget.source : target.topic.words;
    options = pictureChoices(target, pool);
    if (options.length < 4) options = pictureChoices(target, widget.book.all);
  }

  void answer(PictureWord pick) {
    if (choice != null) return;
    final lib = app(context);
    final target = words[index];
    setState(() {
      choice = pick;
      if (pick != target || hint) missed.add(target);
    });
    lib.openPicture(target);
    lib.rate(target.key, pick == target && !hint);
    if (pick == target) HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    final done = index == words.length;
    final target = done ? null : words[index];
    final answered = choice != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find it'),
        actions: [if (target != null) _savePicture(c, target)],
      ),
      body: SafeArea(
        child: centered(
          done
              ? summary()
              : LayoutBuilder(
                builder: (c, b) {
                  final size = math.min(
                    430.0,
                    math.max(230.0, b.maxHeight - 275.0),
                  );
                  return ListView(
                    key: ValueKey(index),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      Row(
                        children: [
                          Text(
                            '${index + 1} of ${words.length}',
                            style: style(13, 800, dim),
                          ),
                          spacer,
                          Expanded(
                            child: progress(
                              (index + (answered ? 1 : 0)) / words.length,
                            ),
                          ),
                        ],
                      ),
                      gap,
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          target!.word,
                          textAlign: TextAlign.center,
                          style: native(lib.course.first, 28),
                        ),
                      ),
                      if (lib.showPictureReading)
                        Text(
                          target.reading,
                          style: style(16, 700, teal),
                          textAlign: TextAlign.center,
                        ),
                      SizedBox(
                        height: 48,
                        child: Center(
                          child:
                              hint || answered
                                  ? Text(
                                    target.english,
                                    style: style(16, 700, dim),
                                  )
                                  : TextButton.icon(
                                    onPressed:
                                        () => setState(() => hint = true),
                                    icon: const Icon(
                                      Icons.lightbulb_outline_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Hint'),
                                  ),
                        ),
                      ),
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: size),
                          child: Column(
                            children: [
                              for (final pair in _rows(options, 2)) ...[
                                _tiles([
                                  for (final o in pair) _answerTile(o, target),
                                ], 2),
                                gap,
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (answered) ...[
                        FilledButton.icon(
                          onPressed:
                              () => setState(() {
                                index++;
                                nextQuestion();
                              }),
                          icon: Icon(
                            index + 1 == words.length
                                ? Icons.done_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(
                            index + 1 == words.length ? 'Finish' : 'Next word',
                          ),
                        ),
                        gap,
                        if (choice != target) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              'You picked ${choice!.word} · ${choice!.english}',
                              style: style(15, 700, dim),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          gap,
                        ],
                        _Example(target),
                      ] else
                        Text(
                          'Tap the matching picture',
                          textAlign: TextAlign.center,
                          style: style(15, 700, dim),
                        ),
                    ],
                  );
                },
              ),
        ),
      ),
      bottomNavigationBar: const NowBar(),
    );
  }

  Widget _answerTile(PictureWord w, PictureWord target) {
    final correct = choice != null && target == w;
    final wrong = choice == w && !correct;
    return Semantics(
      label: w.english,
      button: true,
      selected: choice == w,
      child: AspectRatio(
        aspectRatio: 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color:
                correct
                    ? teal
                    : wrong
                    ? clay
                    : line,
          ),
          child: panel(
            padding: EdgeInsets.zero,
            border: false,
            radius: 17,
            color: Colors.white,
            tap: choice == null ? () => answer(w) : null,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(13),
                  child: PictureArt(w, small: true),
                ),
                if (correct || wrong)
                  Align(
                    alignment: Alignment.topRight,
                    child: circle(
                      correct ? Icons.check_rounded : Icons.close_rounded,
                      size: 34,
                      bg: correct ? teal : clay,
                      fg: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget summary() => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      Center(
        child: circle(
          Icons.auto_awesome_rounded,
          size: 72,
          bg: peach,
          fg: clay,
        ),
      ),
      space,
      Text(
        missed.isEmpty ? 'All matched!' : 'Round complete',
        textAlign: TextAlign.center,
        style: style(27, 800),
      ),
      gap,
      Text(
        '${words.length - missed.length} of ${words.length} without a hint',
        textAlign: TextAlign.center,
        style: style(16, 700, dim),
      ),
      space,
      if (missed.isNotEmpty) ...[
        FilledButton(
          onPressed: () => setState(() => begin(missed.toList())),
          child: Text('Try ${missed.length} again'),
        ),
        gap,
      ],
      FilledButton.tonal(
        onPressed: () => setState(() => begin(widget.source)),
        child: const Text('Another round'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back to pictures'),
      ),
      gap,
      for (final (i, w) in words.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: SizedBox.square(
            dimension: 50,
            child: PictureArt(w, small: true),
          ),
          title: Text(w.word, style: native(app(context).course.first, 18)),
          subtitle: Text(w.english),
          trailing: _savePicture(context, w),
          onTap: () => _openCard(context, words, i),
        ),
    ],
  );
}

Widget _highlighted(BuildContext c, PictureWord word, String line) {
  final lib = app(c);
  final term =
      word.topic.code == 'es'
          ? word.word.replaceFirst(RegExp(r'^(el|la|los|las) '), '')
          : word.word;

  final at = line.toLowerCase().indexOf(term.toLowerCase());
  return SelectableText.rich(
    TextSpan(
      style: native(lib.course.first, 21),
      children: [
        if (at < 0)
          TextSpan(text: line)
        else ...[
          TextSpan(text: line.substring(0, at)),
          TextSpan(
            text: line.substring(at, at + term.length),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: teal,
              backgroundColor: Color(0xFFFFE7B5),
            ),
          ),
          TextSpan(text: line.substring(at + term.length)),
        ],
      ],
    ),
  );
}

class _SwapButton extends StatelessWidget {
  final PicturePattern pattern;
  final PictureWord? initial;
  const _SwapButton(this.pattern, {this.initial});
  @override
  Widget build(BuildContext c) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: teal,
      ),
      onPressed: () {
        final w = initial ?? pattern.options.keys.first;
        app(c).openPicture(w);
        sheet(c, _SwapSheet(pattern, w));
      },
      icon: const Icon(Icons.swap_horiz_rounded),
      label: const Text('Swap the word'),
    ),
  );
}

class _SwapSheet extends StatefulWidget {
  final PicturePattern pattern;
  final PictureWord initial;
  const _SwapSheet(this.pattern, this.initial);
  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  late PictureWord selected = widget.initial;
  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    final current = widget.pattern.options[selected]!;
    return centered(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(widget.pattern.action, style: style(22, 800)),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(c),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          gap,
          Row(
            children: [
              for (final (i, w) in widget.pattern.options.keys.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    label: w.english,
                    button: true,
                    selected: w == selected,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: w == selected ? teal : line,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: panel(
                        tap: () {
                          HapticFeedback.selectionClick();
                          setState(() => selected = w);
                          lib.openPicture(w);
                        },
                        radius: 12,
                        color: Colors.white,
                        padding: const EdgeInsets.all(4),
                        border: false,
                        child: PictureArt(w, small: true),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: Text(selected.english, style: style(16, 800, teal)),
              ),
              _savePicture(c, selected),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 190),
              child: KeyedSubtree(
                key: ValueKey(selected.key),
                child: panel(
                  color: mint,
                  border: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _highlighted(c, selected, current.text),
                      if (lib.showPictureReading &&
                          current.reading.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          current.reading,
                          style: style(15, 600, teal, 1.45),
                        ),
                      ],
                      gap,
                      Text(current.english, style: style(17, 700)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          space,
          Text(widget.pattern.note, style: style(15, 600, dim, 1.48)),
        ],
      ),
    );
  }
}
