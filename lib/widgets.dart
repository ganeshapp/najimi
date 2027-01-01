part of 'main.dart';

const paper = Color(0xFFFAF8F1),
    cream = Color(0xFFFFFEF9),
    ink = Color(0xFF162F30),
    teal = Color(0xFF13574F),
    mint = Color(0xFFE0EEE5),
    clay = Color(0xFFB74427),
    peach = Color(0xFFFCE7D8),
    sun = Color(0xFFFFC573),
    dim = Color(0xFF566766),
    line = Color(0xFFE2E3D9);
const side = EdgeInsets.symmetric(horizontal: 20);
const gap = SizedBox(height: 12),
    space = SizedBox(height: 22),
    spacer = SizedBox(width: 12);
TextStyle style(
  double size, [
  int weight = 600,
  Color color = ink,
  double height = 1.35,
]) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  color: color,
  letterSpacing: size >= 24 ? -0.8 : 0,
  height: height,
);
TextStyle native(Lesson l, [double size = 22, Color color = ink]) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: FontWeight.w600,
  height: 1.45,
  locale: switch (l.code) {
    'zh' => const Locale('zh', 'CN'),
    'ja' => const Locale('ja', 'JP'),
    'es' => const Locale('es', 'ES'),
    _ => const Locale('ko', 'KR'),
  },
);
RoundedRectangleBorder rounded(double radius) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
String two(int n) => n.toString().padLeft(2, '0');
String clock(int ms) => '${two(ms ~/ 60000)}:${two(ms ~/ 1000 % 60)}';
String mb(int bytes) => '${(bytes / 1e6).toStringAsFixed(1)} MB';
String speedText(double s) =>
    '${s.toStringAsFixed(2).replaceAll(RegExp(r"\.?0+$"), "")}×';
String cityName(String t) => switch (t) {
  'zh1' => '上海',
  'zh2' => '长宁',
  'es1' || 'es2' => 'Delicias',
  'ja2' => '高円寺',
  'ja1' => '東京',
  'ko1' || 'ko5' => '서울',
  'ko4' => '전주',
  _ => '부산',
};
// The pictures use two or three equal-height panels. Their order stays
// fixed even when we reorder the courses in the picker.
(String, double) _cover(String track) => switch (track) {
  'zh1' => ('cities', -1.0),
  'zh2' => ('neighbours', -1.0),
  'es2' => ('neighbours', 0.0),
  'ja2' => ('neighbours', 1.0),
  'ko1' => ('cities', 0.0),
  'ko2' => ('cities', 1.0),
  'ko3' => ('korea', -1.0),
  'ko4' => ('korea', 0.0),
  'ko5' => ('korea', 1.0),
  'es1' => ('madrid-tokyo', -1.0),
  'ja1' => ('madrid-tokyo', 1.0),
  _ => throw ArgumentError.value(track),
};
String refKey(Lesson l, RowData r) => '${l.id}/${r['id']}';
void go(BuildContext c, Widget w) =>
    Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));
void openLesson(BuildContext c, Lesson l, {Mode mode = Mode.guided}) =>
    go(c, LessonPage(l, initial: mode));
void toast(BuildContext c, String message) =>
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
Future<void> visit(BuildContext c, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && c.mounted) toast(c, 'Couldn’t open the link. $url');
}

Future<T?> sheet<T>(BuildContext c, Widget child) => showModalBottomSheet<T>(
  context: c,
  useSafeArea: true,
  isScrollControlled: true,
  builder:
      (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .8,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: child,
          ),
        ),
      ),
);
Widget label(String text, [Color color = clay]) => Text(
  text.toUpperCase(),
  style: style(11, 800, color).copyWith(letterSpacing: 1.25),
);
Widget heading(String text, {String? action, VoidCallback? tap}) => Row(
  children: [
    Expanded(child: Text(text, style: style(20, 800))),
    if (action != null) TextButton(onPressed: tap, child: Text(action)),
  ],
);
Widget centered(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 640),
    child: child,
  ),
);
Widget panel({
  required Widget child,
  VoidCallback? tap,
  Color color = cream,
  double radius = 22,
  EdgeInsetsGeometry padding = const EdgeInsets.all(17),
  bool border = true,
}) => Material(
  color: color,
  shape: RoundedRectangleBorder(
    side: border ? const BorderSide(color: line) : BorderSide.none,
    borderRadius: BorderRadius.circular(radius),
  ),
  clipBehavior: Clip.antiAlias,
  child: InkWell(onTap: tap, child: Padding(padding: padding, child: child)),
);
Widget progress(double fraction, {Color color = teal, double height = 5}) =>
    LinearProgressIndicator(
      value: fraction.clamp(0.0, 1.0),
      minHeight: height,
      borderRadius: BorderRadius.circular(20),
      backgroundColor: line,
      color: color,
    );
Widget live(Player p, Widget Function() builder) =>
    ListenableBuilder(listenable: p, builder: (_, _) => builder());
Widget empty(IconData icon, String title, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 36, 16, 28),
  child: Column(
    children: [
      Icon(icon, size: 38, color: teal),
      gap,
      Text(title, style: style(18, 800), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text(text, style: style(15, 500, dim), textAlign: TextAlign.center),
    ],
  ),
);
Widget circle(
  IconData icon, {
  Color bg = mint,
  Color fg = teal,
  double size = 44,
}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
  child: Icon(icon, color: fg, size: size * .54),
);

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext c) => Text.rich(
    TextSpan(
      text: 'najimi',
      children: [TextSpan(text: '.', style: style(38, 800, clay))],
    ),
    style: style(34, 800, ink, 1.1).copyWith(letterSpacing: -1.9),
  );
}

class City extends StatelessWidget {
  final String track;
  final double ratio;
  const City(this.track, {super.key, this.ratio = 2.55});
  @override
  Widget build(BuildContext c) => Semantics(
    image: true,
    label: location(track),
    child: AspectRatio(
      aspectRatio: ratio,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 1000,
            height: 325,
            child: Image.asset(
              'assets/${_cover(track).$1}.webp',
              fit: BoxFit.cover,
              alignment: Alignment(0, _cover(track).$2),
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    ),
  );
}

class SearchBox extends StatefulWidget {
  final String hint;
  final ValueChanged<String> changed;
  const SearchBox(this.hint, this.changed, {super.key});
  @override
  State<SearchBox> createState() => _SearchState();
}

class _SearchState extends State<SearchBox> {
  final editor = TextEditingController();
  @override
  void dispose() {
    editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => TextField(
    controller: editor,
    style: style(15),
    textInputAction: TextInputAction.search,
    onChanged: (v) {
      setState(() {});
      widget.changed(v);
    },
    decoration: InputDecoration(
      hintText: widget.hint,
      hintStyle: style(14, 600, dim),
      filled: true,
      fillColor: cream,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon:
          editor.text.isEmpty
              ? null
              : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  setState(editor.clear);
                  widget.changed('');
                },
              ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: line),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
  );
}

Widget choices(List<String> values, int selected, ValueChanged<int> change) =>
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, title) in values.indexed)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(title),
                selected: selected == i,
                onSelected: (_) => change(i),
              ),
            ),
        ],
      ),
    );
Widget topTitle(BuildContext context, String title) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
  child: Row(
    children: [
      Expanded(child: Text(title, style: style(29, 800))),
      const CourseButton(),
    ],
  ),
);

class CourseButton extends StatelessWidget {
  const CourseButton({super.key});
  @override
  Widget build(BuildContext c) {
    final t = app(c).track;
    return TextButton(
      onPressed: () => chooseCourse(c),
      style: TextButton.styleFrom(
        backgroundColor: mint,
        foregroundColor: teal,
        padding: const EdgeInsets.symmetric(horizontal: 13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${language(t)} ${t.substring(2)}', style: style(13, 800, teal)),
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 19),
        ],
      ),
    );
  }
}

Future<void> chooseCourse(BuildContext c) async {
  final lib = app(c);
  var code = languageCode(lib.track);
  final languages = tracks.where((t) => level(t) == 1).toList();
  final t = await sheet<String>(
    c,
    StatefulBuilder(
      builder:
          (context, select) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose a course', style: style(24, 800)),
              gap,
              LayoutBuilder(
                builder:
                    (_, box) => Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final first in languages)
                          SizedBox(
                            width: (box.maxWidth - 8) / 2,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                backgroundColor:
                                    languageCode(first) == code ? teal : cream,
                                foregroundColor:
                                    languageCode(first) == code
                                        ? Colors.white
                                        : teal,
                                side: const BorderSide(color: line),
                                minimumSize: const Size(0, 46),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                shape: rounded(16),
                              ),
                              onPressed:
                                  () =>
                                      select(() => code = languageCode(first)),
                              child: Text(
                                language(first),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
              ),
              space,
              for (final t in tracks.where((t) => languageCode(t) == code))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: panel(
                    color: t == lib.track ? mint : cream,
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    tap: () => Navigator.pop(c, t),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: City(t, ratio: 1),
                          ),
                        ),
                        spacer,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                levelName(t),
                                style: style(
                                  13,
                                  800,
                                  t == lib.track ? teal : clay,
                                ),
                              ),
                              Text(storyName(t), style: style(16, 800)),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      location(t),
                                      style: style(12, 600, dim),
                                    ),
                                  ),
                                  Text(
                                    '  ·  ${lib.done(t)} / ${lib.courses[t]!.length}',
                                    style: style(12, 600, dim),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (t == lib.track)
                          const Icon(Icons.check_circle_rounded, color: teal),
                      ],
                    ),
                  ),
                ),
              gap,
              Text(
                'Your place in each course is saved on this phone.',
                style: style(14, 500, dim),
              ),
            ],
          ),
    ),
  );
  if (t != null && c.mounted) lib.choose(t);
}

Widget lessonMenu(BuildContext c, Lesson l) {
  final p = app(c).player;
  return PopupMenuButton<String>(
    tooltip: 'Lesson options',
    icon: const Icon(Icons.more_horiz_rounded),
    itemBuilder:
        (_) => [
          if (!p.installed(l))
            const PopupMenuItem(
              value: 'import',
              child: Text('Import a lesson ZIP'),
            ),
          if (!p.installed(l))
            const PopupMenuItem(value: 'help', child: Text('Download options')),
          if (p.hasAudio(l) && !p.downloading(l))
            const PopupMenuItem(value: 'remove', child: Text('Remove audio')),
          const PopupMenuItem(value: 'url', child: Text('Copy download link')),
        ],
    onSelected: (v) async {
      if (v == 'help') downloadOptions(c, l);
      if (v == 'import') {
        await p.importArchive(l);
      }
      if (v == 'remove' && c.mounted) await removeAudio(c, l);
      if (v == 'url') {
        await Clipboard.setData(ClipboardData(text: l.url));
        if (c.mounted) toast(c, 'Download link copied');
      }
    },
  );
}

Future<void> removeAudio(BuildContext c, Lesson l) async {
  final p = app(c).player;
  final yes = await showDialog<bool>(
    context: c,
    builder:
        (d) => AlertDialog(
          title: const Text('Remove this audio?'),
          content: Text(
            'Free ${mb(p.storedBytes(l))} from “${l.title}”. You’ll keep your place, saved lines and notes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: const Text('Keep'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Remove'),
            ),
          ],
        ),
  );
  if (yes == true) await p.remove(l);
}

Widget transfer(Player p, Lesson l) => Row(
  children: [
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${p.downloadStage}  ${(p.downloadProgress * 100).round()}%',
            style: style(13, 700, teal),
          ),
          const SizedBox(height: 7),
          progress(p.downloadProgress),
        ],
      ),
    ),
    IconButton(
      onPressed: p.cancelDownload,
      tooltip: 'Cancel download',
      icon: const Icon(Icons.close_rounded),
    ),
  ],
);
Widget downloadButton(BuildContext c, Lesson l, {VoidCallback? then}) {
  final p = app(c).player;
  if (p.downloading(l)) return transfer(p, l);
  final update = p.needsUpdate(l);
  final action = update ? 'Update' : 'Download';
  return FilledButton.icon(
    onPressed:
        p.downloadId.isNotEmpty
            ? null
            : () async {
              await p.download(l);
              if (c.mounted &&
                  p.installed(l) &&
                  ModalRoute.of(c)?.isCurrent == true) {
                then?.call();
              }
            },
    icon: Icon(
      update ? Icons.system_update_alt_rounded : Icons.download_rounded,
    ),
    label: Text(
      p.downloadId.isNotEmpty
          ? 'Another lesson is downloading'
          : then == null
          ? '$action · ${mb(l.downloadBytes)}'
          : '$action & play · ${mb(l.downloadBytes)}',
      textAlign: TextAlign.center,
    ),
  );
}

Widget speaker(BuildContext c, Lesson l, RowData r) {
  final p = app(c).player;
  return live(p, () {
    final active = p.referenceLesson == l.id && p.referenceAudio == r['audio'];
    return IconButton(
      tooltip: active ? 'Stop example' : 'Listen',
      onPressed: () async {
        if (active) {
          await p.stopReference();
          return;
        }
        if (!p.installed(l)) {
          await sheet<void>(
            c,
            live(
              p,
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.title, style: style(22, 800)),
                  gap,
                  Text(
                    p.needsUpdate(l)
                        ? 'Update this lesson to hear the new voices.'
                        : 'Get this lesson once to hear every example offline.',
                    style: style(15, 500, dim),
                  ),
                  space,
                  if (!p.installed(l))
                    downloadButton(c, l)
                  else
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(c);
                        p.playReference(l, r['audio']);
                      },
                      label: const Text('Play example'),
                      icon: const Icon(Icons.volume_up_rounded),
                    ),
                ],
              ),
            ),
          );
        } else {
          await p.playReference(l, r['audio']);
        }
      },
      icon: Icon(
        active ? Icons.stop_circle_rounded : Icons.volume_up_outlined,
        color: teal,
      ),
    );
  });
}

Widget star(BuildContext c, Lesson l, RowData r) {
  final lib = app(c);
  final key = refKey(l, r), on = lib.saved.contains(key);
  return IconButton(
    tooltip: on ? 'Unsave' : 'Save',
    onPressed: () => lib.mark(key),
    icon: Icon(
      on ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
      color: on ? clay : dim,
    ),
  );
}

Future<void> downloadOptions(BuildContext c, Lesson l) async {
  final p = app(c).player;
  final name = Uri.parse(l.url).pathSegments.last;
  final action = await sheet<String>(
    c,
    Builder(
      builder:
          (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label('${location(l.track)}  ·  Lesson ${two(l.number)}'),
              gap,
              Text(l.title, style: style(22, 800)),
              gap,
              Text(
                'If GitHub is unavailable, try another network or transfer this ZIP from a computer. Keep the file zipped.',
                style: style(15, 600, dim, 1.5),
              ),
              gap,
              panel(
                color: mint,
                border: false,
                child: Text(
                  '$name  ·  ${mb(l.downloadBytes)}',
                  style: style(14, 800, teal),
                ),
              ),
              gap,
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.open_in_browser_rounded),
                title: const Text('Download in browser'),
                onTap: () => visit(d, l.url),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy ZIP link'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: l.url));
                  if (d.mounted) Navigator.pop(d, 'copied');
                },
              ),
              gap,
              FilledButton.icon(
                onPressed: () => Navigator.pop(d, 'import'),
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Choose downloaded ZIP'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(d, 'retry'),
                child: const Text('Retry in Najimi'),
              ),
            ],
          ),
    ),
  );
  if (!c.mounted) return;
  if (action == 'import') await p.importArchive(l);
  if (action == 'retry') await p.download(l);
  if (action == 'copied' && c.mounted) toast(c, 'Download link copied');
}
