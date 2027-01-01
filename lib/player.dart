import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';
import 'player_session.dart';
import 'player_storage.dart';

export 'player_session.dart';

/// A single player follows the Android foreground service between screens.
/// Native playback and periodic bookmarks keep running when Flutter sleeps.
class Player extends ChangeNotifier with WidgetsBindingObserver {
  Player({
    Future<Directory> Function()? directoryProvider,
    HttpClient Function()? clientFactory,
  }) {
    _store = LessonStore(
      _changed,
      _report,
      directory: directoryProvider,
      client: clientFactory,
    );
  }

  late final LessonStore _store;
  SharedPreferences? _preferences;
  final _sessions = Expando<Map<Mode, Session>>();
  final _catalog = <String, Lesson>{};
  final _saved = <String, Bookmark>{};
  Future<void>? _opening;
  Timer? _poll;
  bool _visible = true;
  bool _disposed = false;
  bool _starting = false;
  bool _ready = false;
  int _referenceGeneration = 0;
  int _commandId = 0;
  int _readId = 0;
  String _ticket = '';
  String _lastError = '';

  String error = '';
  String referenceAudio = '';
  String referenceLesson = '';
  Lesson? current;
  Mode mode = Mode.guided;
  bool playing = false;
  bool active = false;
  bool completed = false;
  int positionMs = 0;
  int durationMs = 0;
  int index = 0;
  double speed = 1;
  bool get busy => _starting || downloadId.isNotEmpty;
  bool get preparing => _starting;
  String get downloadId => _store.downloadId;
  String get downloadStage => _store.stage;
  double get downloadProgress => _store.progress;

  bool installed(Lesson lesson) => _store.installed(lesson);
  bool hasAudio(Lesson lesson) => _store.hasAudio(lesson);
  bool needsUpdate(Lesson lesson) => hasAudio(lesson) && !installed(lesson);
  int storedBytes(Lesson lesson) => _store.storedBytes(lesson);
  bool downloading(Lesson lesson) => downloadId == lesson.id;
  bool activeFor(Lesson lesson, Mode selected) =>
      active && current?.id == lesson.id && mode == selected;

  Map<String, dynamic>? get step {
    final lesson = current;
    if (!active || lesson == null) return null;
    return session(lesson, mode).timeline[index];
  }

  bool get yourTurn {
    final item = step;
    return item != null &&
        (item['repeat'] == true || item['recall'] == true) &&
        positionMs >= (item['speechEndMs'] as int) &&
        positionMs < (item['endMs'] as int);
  }

  int get remainingMs => ((step?['endMs'] as int? ?? durationMs) - positionMs)
      .clamp(0, durationMs);

  Session session(Lesson lesson, [Mode selected = Mode.guided]) {
    final plans = _sessions[lesson] ??= {};
    return plans.putIfAbsent(selected, () => Session(lesson, selected));
  }

  Bookmark bookmark(Lesson lesson, [Mode selected = Mode.guided]) {
    final key = _key(lesson, selected);
    final saved = _saved[key];
    if (saved != null && saved.revision == lesson.revision) return saved;
    if (saved != null &&
        saved.revision + 1 == lesson.revision &&
        lesson.previousChapterMs.isNotEmpty) {
      // Until the first play writes a new native bookmark, the old one is
      // still the source of truth. Map it once per launch, even when offline.
      return _saved[key] = saved.retimed(lesson, selected);
    }
    return Bookmark(
      durationMs:
          selected == Mode.guided
              ? lesson.durationMs
              : session(lesson, selected).durationMs,
      revision: lesson.revision,
    );
  }

  String _key(Lesson lesson, Mode mode) => '${lesson.id}::${mode.name}';

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void _report(String message) {
    error = message;
    _changed();
  }

  void clearError() {
    if (error.isNotEmpty) _report('');
  }

  Future<void> initialize(List<Lesson> lessons) => _opening ??= _init(lessons);

  Future<void> _init(List<Lesson> lessons) async {
    if (_disposed) return;
    WidgetsBinding.instance.addObserver(this);
    _catalog.addEntries(lessons.map((l) => MapEntry(l.id, l)));
    try {
      _preferences = await SharedPreferences.getInstance();
      final saved = _preferences?.getDouble('najimi.playbackSpeed') ?? 1.0;
      if (saved.isFinite) speed = saved.clamp(.5, 1.5);
    } catch (_) {
      // A damaged preference must not block offline listening.
    }
    try {
      await _store.open(lessons);
      _ready = true;
    } catch (_) {
      _report(
        'Couldn’t open the audio folder. Check your free space and reopen Najimi.',
      );
    }
    await refresh();
  }

  Future<void> _transfer(Lesson lesson, bool local) async {
    await _opening;
    if (_disposed) return;
    if (!_ready) {
      _report('Audio storage isn’t available. Reopen Najimi and try again.');
      return;
    }
    clearError();
    await _store.acquire(lesson, local: local);
  }

  Future<void> download(Lesson lesson) => _transfer(lesson, false);
  Future<void> importArchive(Lesson lesson) => _transfer(lesson, true);
  void cancelDownload() => _store.cancel();

  Future<void> remove(Lesson lesson) async {
    if (downloading(lesson)) {
      cancelDownload();
      return;
    }
    clearError();
    if (referenceLesson == lesson.id) await stopReference();
    if (current?.id == lesson.id && (active || _starting)) await stop();
    try {
      await _store.remove(lesson);
    } catch (_) {
      _report('Couldn’t remove the recording. Your progress is saved.');
    }
  }

  Future<void> _bookmarks() async {
    final state = await lessonChannel.invokeMapMethod<String, dynamic>(
      'bookmarks',
    );
    if (_disposed || state == null) return;
    for (final entry in state.entries) {
      if (entry.value is! Map) continue;
      final mark = Bookmark.fromMap(entry.value as Map);
      final previous = _saved[entry.key];
      if (previous == null || previous.lastPlayed < mark.lastPlayed) {
        _saved[entry.key] = mark;
      }
    }
  }

  Future<void> refresh() async {
    if (_disposed) return;
    try {
      await _bookmarks();
      await _status();
    } on MissingPluginException {
      // The native player is available only on Android.
    } on PlatformException {
      _report('Couldn’t read playback progress. Try tapping play again.');
    }
    _changed();
  }

  void _schedule() {
    _poll?.cancel();
    if (_disposed || !active || !_visible || _starting) return;
    _poll = Timer(Duration(milliseconds: playing ? 220 : 750), () async {
      try {
        await _status();
      } on PlatformException {
        _schedule();
      } on MissingPluginException {
        // Activity detached.
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (_visible) {
      unawaited(refresh());
    } else {
      _poll?.cancel();
    }
  }

  /// Each start carries a token. Ignore stale callbacks until the service
  /// acknowledges the exact lesson and mode that Flutter requested.
  Future<bool> _status({String? expected}) async {
    if (_disposed || (_starting && expected == null)) return false;
    final read = ++_readId;
    final data = await lessonChannel.invokeMapMethod<String, dynamic>('status');
    if (_disposed || read != _readId || data == null) return false;
    final token = data['ticket'] as String? ?? '';
    if (expected != null && (token != expected || data['loading'] == true)) {
      return false;
    }
    final lesson = _catalog[data['id']];
    if (lesson == null ||
        !installed(lesson) ||
        (data['revision'] != null && data['revision'] != lesson.revision)) {
      if (active) {
        active = playing = false;
        _changed();
      }
      return false;
    }
    final selected =
        Mode.values.where((m) => m.name == data['mode']).firstOrNull ??
        Mode.guided;
    final plan = session(lesson, selected);
    final previous = positionMs;
    final wasPlaying = playing;
    final wasActive = active;
    final changedLesson =
        token != _ticket || current?.id != lesson.id || mode != selected;
    final speedValue = data['speed'];
    if (speedValue is num && data['active'] == true) {
      speed = (speedValue * 100).roundToDouble() / 100;
    }
    current = lesson;
    _ticket = token;
    mode = selected;
    active = data['active'] == true;
    playing = data['playing'] == true;
    completed = data['completed'] == true;
    durationMs = plan.durationMs;
    positionMs = (data['positionMs'] as int? ?? 0).clamp(0, durationMs);
    index = plan.indexAt(positionMs);
    final message = data['error'] as String? ?? '';
    final previousError = _lastError;
    _lastError = message;
    if (message.isNotEmpty && (message != previousError || changedLesson)) {
      error = message;
    }
    if (changedLesson ||
        positionMs != previous ||
        playing != wasPlaying ||
        active != wasActive ||
        previousError != message) {
      final timestamp =
          data['lastPlayed'] as int? ?? DateTime.now().millisecondsSinceEpoch;
      if (timestamp > 0 &&
          ((active && data['loading'] != true) || (completed && wasActive))) {
        _saved[_key(lesson, selected)] = Bookmark(
          positionMs: positionMs,
          durationMs: durationMs,
          completed: completed,
          lastPlayed: timestamp,
          revision: lesson.revision,
        );
      }
      _changed();
    }
    _schedule();
    return true;
  }

  Future<void> play(
    Lesson lesson, {
    Mode mode = Mode.guided,
    int? fromMs,
  }) async {
    await _opening;
    if (_disposed) return;
    clearError();
    if (!installed(lesson)) {
      _report('Download this lesson to listen offline.');
      return;
    }
    if (activeFor(lesson, mode) && fromMs == null) {
      if (!playing) await resume();
      return;
    }
    final command = ++_commandId;
    _poll?.cancel();
    _readId++;
    _starting = true;
    _changed();
    try {
      await stopReference();
      if (_disposed || command != _commandId) return;
      final plan = session(lesson, mode);
      final start = (fromMs ?? bookmark(lesson, mode).resumeMs).clamp(
        0,
        plan.durationMs - 1,
      );
      final token = '${DateTime.now().microsecondsSinceEpoch}-$command';
      await lessonChannel.invokeMethod<void>('start', {
        'path': _store.path(lesson, 'lesson.m4a'),
        'id': lesson.id,
        'title': lesson.title,
        'mode': mode.name,
        'revision': lesson.revision,
        'ticket': token,
        'startMs': plan.startMs,
        'endMs': plan.endMs,
        'positionMs': start,
        'speed': speed,
        'steps': plan.timeline.map((t) => t['startMs'] as int).toList(),
      });
      final timer = Stopwatch()..start();
      while (!_disposed && command == _commandId) {
        if (await _status(expected: token)) break;
        if (timer.elapsed > const Duration(seconds: 12)) {
          await lessonChannel.invokeMethod<void>('stop');
          _report('Playback took too long to start. Please try again.');
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    } catch (_) {
      if (!_disposed && command == _commandId) {
        _report('Couldn’t open this lesson. Try downloading it again.');
      }
    } finally {
      if (command == _commandId) {
        _starting = false;
        _schedule();
        _changed();
      }
    }
  }

  Future<void> _action(String action, [Object? args]) async {
    if (_disposed) return;
    clearError();
    _readId++;
    try {
      await lessonChannel.invokeMethod<void>(action, args);
      await _status();
    } catch (_) {
      _report('Couldn’t control playback. Try opening the lesson again.');
    }
  }

  Future<void> pause() => _action('pause');
  Future<void> resume() => _action('resume');

  Future<void> stop() async {
    _commandId++;
    _starting = false;
    await _action('stop');
    await refresh();
  }

  Future<void> seek(int ms) => _action('seek', {'ms': ms.clamp(0, durationMs)});
  Future<void> jump(int ms) =>
      _action('jump', {'ms': ms.clamp(-durationMs, durationMs)});
  Future<void> repeatPart() => _action('repeat');

  Future<void> setSpeed(double value) async {
    if (!value.isFinite) return;
    speed = value.clamp(.5, 1.5);
    _changed();
    await _action('speed', {'speed': speed});
    try {
      await _preferences?.setDouble('najimi.playbackSpeed', speed);
    } catch (_) {
      _report('Playback speed changed for this visit only.');
    }
  }

  Future<void> playReference(Lesson lesson, String audio) async {
    await _opening;
    if (_disposed) return;
    clearError();
    if (!installed(lesson)) {
      _report('Download this lesson to hear its examples.');
      return;
    }
    final request = ++_referenceGeneration;
    referenceAudio = audio;
    referenceLesson = lesson.id;
    _changed();
    try {
      final path = _store.path(lesson, audio);
      if (!audio.startsWith('reference/')) throw const FormatException();
      final played = lessonChannel.invokeMethod<void>('playReference', {
        'path': path,
        'speed': speed,
      });
      unawaited(refresh());
      await played;
    } catch (_) {
      if (request == _referenceGeneration) {
        _report('Couldn’t play this example.');
      }
    } finally {
      if (request == _referenceGeneration) {
        referenceAudio = referenceLesson = '';
        _changed();
      }
    }
  }

  Future<void> stopReference() async {
    if (referenceAudio.isEmpty) return;
    _referenceGeneration++;
    referenceAudio = referenceLesson = '';
    _changed();
    await _action('stopReference');
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _store.dispose();
    super.dispose();
  }
}
