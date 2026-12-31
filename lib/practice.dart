part of 'main.dart';

class Practice extends StatefulWidget {
  final Lesson lesson;
  const Practice(this.lesson, {super.key});
  @override
  State<Practice> createState() => _PracticeState();
}

class _PracticeState extends State<Practice> {
  Lesson get l => widget.lesson;
  int index = 0, hints = 0;
  bool show = false;
  String? selection;
  final tried = <String>{};
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void reset(int i) {
    app(context).player.stopReference();
    setState(() {
      index = i;
      hints = 0;
      show = false;
      selection = null;
      tried.clear();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void showFeedback() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext c) {
    final lib = app(c);
    final count = l.practice.length;
    final complete = index >= count;
    final ex = complete ? null : l.practice[index];
    return Scaffold(
      appBar: AppBar(title: Text('Practice · ${two(l.number)}')),
      body: SafeArea(
        child: centered(
          ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              progress(complete ? 1 : index / count),
              space,
              if (ex != null) ...[
                label('${index + 1} / $count   ·   ${ex["title"]}'),
                gap,
                Text(ex['prompt'], style: style(22, 800)),
                space,
                if (ex['kind'] == 'reply')
                  ...reply(c, lib, ex)
                else
                  ...sayIt(c, lib, ex),
                if (!show) ...[
                  for (final h in maps(ex['hints']).take(hints))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        '${h["label"]}  ·  ${h["text"]}',
                        style: style(15, 600, dim),
                      ),
                    ),
                  if (hints < maps(ex['hints']).length)
                    TextButton.icon(
                      onPressed: () {
                        setState(() => hints++);
                        showFeedback();
                      },
                      icon: const Icon(Icons.lightbulb_outline_rounded),
                      label: const Text('Give me a clue'),
                    ),
                ],
                if (show && ex['kind'] == 'reply') ...[
                  gap,
                  ReferenceCard(l, l.byId[ex['answerRefId']]!),
                  space,
                  FilledButton(
                    onPressed: () => reset(index + 1),
                    child: Text(index == count - 1 ? 'Finish' : 'Next'),
                  ),
                ],
              ] else ...[
                Center(child: circle(Icons.done_all_rounded, size: 72)),
                space,
                Text(
                  'You took both sides.',
                  style: style(25, 800),
                  textAlign: TextAlign.center,
                ),
                gap,
                Text(
                  'Try a different answer the next time you hear one of these lines.',
                  style: style(16, 600, dim),
                  textAlign: TextAlign.center,
                ),
                space,
                FilledButton(
                  onPressed: () => Navigator.pop(c),
                  child: const Text('Done'),
                ),
                TextButton(
                  onPressed: () => reset(0),
                  child: const Text('Practise again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget question(BuildContext c, RowData r) => panel(
    color: mint,
    border: false,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r['ko'], style: native(l, 22)),
              if (l.chinese && app(c).setting('pinyin')) ...[
                gap,
                Text(r['py'], style: style(16, 600, teal)),
              ],
            ],
          ),
        ),
        speaker(c, l, r),
      ],
    ),
  );
  List<Widget> reply(BuildContext c, Library lib, RowData ex) {
    final options = maps(ex['choices']);
    final selected = options.where((a) => a['id'] == selection).firstOrNull;
    return [
      question(c, l.byId[ex['sourceRefId']]!),
      space,
      for (final a in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: panel(
            color:
                tried.contains(a['id'])
                    ? a['correct']
                        ? mint
                        : peach
                    : cream,
            tap:
                show
                    ? null
                    : () {
                      setState(() {
                        tried.add(a['id']);
                        selection = a['id'];
                        show = a['correct'];
                      });
                      if (show) lib.pass(ex['id']);
                      showFeedback();
                    },
            child: Row(
              children: [
                Expanded(child: Text(a['text'], style: style(16, 700))),
                if (tried.contains(a['id']))
                  Icon(
                    a['correct']
                        ? Icons.check_circle_rounded
                        : Icons.close_rounded,
                    color: a['correct'] ? teal : clay,
                  ),
              ],
            ),
          ),
        ),
      if (selected != null) ...[
        gap,
        Text(
          show ? 'That’s it.' : 'Try another reply.',
          style: style(17, 800, show ? teal : clay),
        ),
        Text(
          selected['feedback'] ?? ex['explanation'],
          style: style(15, 500, dim, 1.5),
        ),
      ],
    ];
  }

  List<Widget> sayIt(BuildContext c, Library lib, RowData ex) {
    final r = l.byId[ex['answerRefId']]!;
    return [
      if (ex['baseRefId'] != null) ...[
        label('Start from here', teal),
        gap,
        question(c, l.byId[ex['baseRefId']]!),
        space,
      ],
      if (!show) ...[
        Text(
          'Say it aloud in ${language(l.track)}, then compare.',
          style: style(15, 600, dim),
        ),
        gap,
        FilledButton(
          onPressed: () {
            setState(() => show = true);
            showFeedback();
          },
          child: const Text('Show a possible reply'),
        ),
      ] else ...[
        ReferenceCard(l, r),
        gap,
        if (ex['explanation'] != r['en'])
          Text(ex['explanation'], style: style(16, 600, dim)),
        if (!lib.setting('meaning')) Text(r['en'], style: style(16, 600, dim)),
        space,
        FilledButton(
          onPressed: () {
            lib.pass(ex['id']);
            reset(index + 1);
          },
          child: const Text('Got it'),
        ),
        TextButton(
          onPressed: () => reset(index),
          child: const Text('Try it again'),
        ),
      ],
    ];
  }
}
