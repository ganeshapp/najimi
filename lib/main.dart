import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'model.dart';
import 'picture_book.dart';
import 'player.dart';

part 'home.dart';
part 'reading.dart';
part 'pictures.dart';
part 'picture_cards.dart';
part 'picture_scenes.dart';
part 'lesson.dart';
part 'practice.dart';
part 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: paper,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const Najimi());
}

class Library extends ChangeNotifier {
  final List<Lesson> all;
  final Player player;
  final SharedPreferences prefs;
  late final byId = {for (final l in all) l.id: l};
  late final courses = {
    for (final t in tracks) t: all.where((l) => l.track == t).toList(),
  };
  late String track;
  late Set<String> saved, passed;
  late Map<String, dynamic> recall;
  bool browsingPictures = false;
  final _pictureBooks = <String, Future<PictureBook>>{};
  Future<PictureBook> pictures(String code) =>
      _pictureBooks.putIfAbsent(code, () => PictureBook.load(code));
  bool get pictureLabels => setting('pictureLabels');
  bool get showPictureReading => switch (languageCode(track)) {
    'ko' => prefs.getBool('pictureKorean') ?? false,
    'zh' => setting('pinyin'),
    'ja' => setting('romaji'),
    _ => false,
  };
  void openPicture(PictureWord w) {
    final ids = prefs.getStringList('seenPictures')?.toSet() ?? <String>{};
    if (!ids.add(w.key)) return;
    prefs.setStringList('seenPictures', ids.toList());
    notifyListeners();
  }

  Set<String> get seenPictures =>
      (prefs.getStringList('seenPictures') ?? []).toSet();

  Library(this.all, this.prefs, this.player) {
    final last = prefs.getString('track');
    track = tracks.contains(last) ? last! : 'zh1';
    saved = (prefs.getStringList('saved') ?? []).toSet();
    passed = (prefs.getStringList('passed') ?? []).toSet();
    recall = jsonDecode(prefs.getString('recall') ?? '{}');
  }
  static Future<Library> load() async {
    final data = readLessons();
    final prefs = await SharedPreferences.getInstance();
    final lib = Library(await data, prefs, Player());
    await lib.player.initialize(lib.all);
    return lib;
  }

  List<Lesson> get course => courses[track]!;
  Lesson get next => nextFor(track);
  Lesson nextFor(String target) {
    final course = courses[target]!;
    final unfinished =
        course.where((l) => !player.bookmark(l).completed).toList();
    if (unfinished.isEmpty) return course.last;
    final started =
        unfinished.where((l) => player.bookmark(l).positionMs > 0).toList()
          ..sort(
            (a, b) => player
                .bookmark(b)
                .lastPlayed
                .compareTo(player.bookmark(a).lastPlayed),
          );
    return started.firstOrNull ?? unfinished.first;
  }

  int done(String t) =>
      courses[t]!.where((l) => player.bookmark(l).completed).length;
  bool setting(String name) => prefs.getBool(name) ?? true;
  bool showReading(Lesson lesson) {
    final key = lesson.readingKey;
    return key != null && setting(key);
  }

  void change(String name, bool on) {
    prefs.setBool(name, on);
    notifyListeners();
  }

  void choose(String value) {
    track = value;
    prefs.setString('track', track);
    notifyListeners();
  }

  void mark(String key) {
    if (!saved.add(key)) saved.remove(key);
    prefs.setStringList('saved', saved.toList());
    notifyListeners();
    HapticFeedback.selectionClick();
  }

  void pass(String key) {
    passed.add(key);
    prefs.setStringList('passed', passed.toList());
    notifyListeners();
  }

  bool due(String key) =>
      ((recall[key]?['due'] as int?) ?? 0) <=
      DateTime.now().millisecondsSinceEpoch;
  void rate(String key, bool remembered) {
    final i = (recall[key]?['level'] as int?) ?? 0;
    const days = [1, 3, 7, 14, 30, 60];
    final delay = remembered ? Duration(days: days[i]) : Duration.zero;
    recall[key] = {
      'level': remembered ? math.min(i + 1, days.length - 1) : 0,
      'due': DateTime.now().add(delay).millisecondsSinceEpoch,
    };
    prefs.setString('recall', jsonEncode(recall));
    notifyListeners();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }
}

class Scope extends InheritedNotifier<Library> {
  const Scope(Library library, {required super.child, super.key})
    : super(notifier: library);
}

Library app(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;

class Najimi extends StatefulWidget {
  final Library? library;
  const Najimi({super.key, this.library});
  @override
  State<Najimi> createState() => _NajimiState();
}

class _NajimiState extends State<Najimi> {
  final messages = GlobalKey<ScaffoldMessengerState>();
  Library? lib;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final l = widget.library ?? await Library.load();
      if (!mounted) {
        l.dispose();
        return;
      }
      l.player.addListener(report);
      setState(() => lib = l);
      report();
    } catch (e, s) {
      debugPrint('Library startup failed $e\n$s');
      if (mounted) setState(() => failed = true);
    }
  }

  final navigation = GlobalKey<NavigatorState>();
  bool reporting = false;
  void report() {
    final p = lib?.player;
    if (reporting || p == null || p.error.isEmpty) return;
    final failedLesson = lib?.byId[p.downloadId];
    reporting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      reporting = false;
      if (!mounted || p.error.isEmpty) return;
      messages.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(p.error),
            showCloseIcon: failedLesson == null,
            duration: Duration(seconds: failedLesson == null ? 4 : 9),
            action:
                failedLesson == null
                    ? null
                    : SnackBarAction(
                      label: 'Options',
                      textColor: sun,
                      onPressed: () {
                        final c = navigation.currentState?.overlay?.context;
                        if (c != null && !p.installed(failedLesson)) {
                          downloadOptions(c, failedLesson);
                        }
                      },
                    ),
          ),
        );
      p.clearError();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    lib?.player.removeListener(report);
    lib?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Najimi',
    debugShowCheckedModeBanner: false,
    navigatorKey: navigation,
    scaffoldMessengerKey: messages,
    theme: ThemeData(
      fontFamily: 'Manrope',
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        onPrimary: Colors.white,
        secondary: clay,
        surface: paper,
        onSurface: ink,
      ),
      scaffoldBackgroundColor: paper,
      dividerColor: line,
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        titleTextStyle: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, space: 1),
      iconTheme: const IconThemeData(color: ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          textStyle: style(16, 800),
          shape: rounded(16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: style(14, 800),
          minimumSize: const Size(46, 46),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cream,
        selectedColor: mint,
        showCheckmark: false,
        side: const BorderSide(color: line),
        shape: rounded(20),
        labelStyle: style(13, 700),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: ink,
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: paper,
        showDragHandle: true,
      ),
      splashFactory: InkRipple.splashFactory,
    ),
    builder:
        (context, child) => lib == null ? child! : Scope(lib!, child: child!),
    home:
        lib == null
            ? Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Brand(),
                    const SizedBox(height: 24),
                    if (failed) ...[
                      const Text('Couldn’t open your lessons.'),
                      TextButton(
                        onPressed: () {
                          setState(() => failed = false);
                          start();
                        },
                        child: const Text('Try again'),
                      ),
                    ] else
                      const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
              ),
            )
            : const Home(),
  );
}
