import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:najimi/model.dart';
import 'package:najimi/player.dart';
import 'package:najimi/player_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _bytes = [80, 75, 3, 4, 5, 6];

class _Headers extends Fake implements HttpHeaders {
  final String? location;
  _Headers(this.location);
  @override
  String? value(String name) =>
      name == HttpHeaders.locationHeader ? location : null;
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  _Response(List<int> bytes, this.location)
    : contentLength = bytes.length,
      super(Stream.fromIterable([bytes.sublist(0, 2), bytes.sublist(2)]));

  final String? location;
  @override
  HttpHeaders get headers => _Headers(location);
  @override
  final int contentLength;
  @override
  int get statusCode => isRedirect ? 302 : 200;
  @override
  bool get isRedirect => location != null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request extends Fake implements HttpClientRequest {
  final String? location;
  _Request(this.location);
  @override
  bool followRedirects = true;

  @override
  Future<HttpClientResponse> close() async {
    expect(followRedirects, isFalse);
    return _Response(_bytes, location);
  }
}

class _Client extends Fake implements HttpClient {
  final requests = <Uri>[];
  String? redirect;
  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests.add(url);
    final request = _Request(redirect);
    redirect = null;
    return request;
  }

  @override
  void close({bool force = false}) {}
}

/// Acts as the native service and file picker. Real files ensure an interrupted
/// transfer can't be mistaken for a complete installation on a fresh launch.
class _Android {
  final calls = <MethodCall>[];
  final state = <String, dynamic>{};
  final bookmarks = <String, dynamic>{};
  List<int> archive = _bytes;
  bool omitReference = false;
  Completer<bool>? pendingImport;
  final importStarted = Completer<void>();

  Future<Object?> handle(MethodCall call) async {
    calls.add(call);
    final args = call.arguments as Map? ?? {};
    switch (call.method) {
      case 'status':
        return state;
      case 'bookmarks':
        return bookmarks;
      case 'import':
        if (!importStarted.isCompleted) importStarted.complete();
        if (pendingImport != null) return pendingImport!.future;
        await File(args['path'] as String).writeAsBytes(archive);
        return true;
      case 'cancel':
        pendingImport?.complete(false);
        return null;
      case 'unpack':
        for (final member in (args['files'] as Map).entries) {
          if (omitReference && member.key != 'lesson.m4a') continue;
          final f = File([args['destination'], member.key].join('/'));
          await f.create(recursive: true);
          await f.writeAsBytes(List.filled(member.value as int, 0));
        }
        return true;
      case 'start':
        state.addAll(Map<String, dynamic>.from(args));
        state['active'] = state['playing'] = true;
        state['completed'] = false;
      case 'stop':
        state['active'] = state['playing'] = false;
      case 'playReference':
      case 'pause':
        state['playing'] = false;
      case 'resume':
        state['playing'] = true;
      case 'seek':
        state['positionMs'] = args['ms'];
      case 'jump':
        state['positionMs'] += args['ms'];
      case 'speed':
        state['speed'] = args['speed'];
      default:
        throw UnsupportedError(call.method);
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalog = decodeLessons(File('assets/course.json').readAsStringSync());

  test('catalog sessions use whole turns and their own chapter clocks', () {
    expect(catalog, isNotEmpty);
    for (final item in catalog) {
      final guided = Session(item);
      final rehearsal = Session(item, Mode.rehearsal);
      final review = Session(item, Mode.review);
      expect(guided.durationMs, item.durationMs);
      expect(rehearsal.endMs, review.startMs);
      expect(review.endMs, lessThan(guided.endMs));
      for (final short in [rehearsal, review]) {
        expect(short.timeline.first['startMs'], 0, reason: item.id);
        expect(short.chapters.first['startMs'], 0);
        expect(
          short.timeline.last['endMs'],
          lessThanOrEqualTo(short.durationMs),
        );
        for (final row in short.timeline) {
          final time = row['startMs'] as int;
          expect(short.timeline[short.indexAt(time)], row);
          expect(
            guided.timeline[guided.indexAt(time + short.startMs)]['text'],
            row['text'],
          );
        }
      }
    }
  });

  test('invalid mode boundaries never cut a recording in mid-sentence', () {
    final sample = catalog.first;
    final broken = Lesson({
      ...sample.json,
      'chapters': [
        for (final c in sample.chapters)
          {...c, if (c['id'] == 'recall') 'startMs': (c['startMs'] as int) + 1},
      ],
    });
    expect(() => Session(broken, Mode.review), throwsFormatException);
  });

  test(
    'bookmarks give two seconds of context, completed sessions replay from zero',
    () {
      expect(const Bookmark(positionMs: 500).resumeMs, 0);
      expect(const Bookmark(positionMs: 8000).resumeMs, 6000);
      const done = Bookmark(
        positionMs: 60000,
        durationMs: 60000,
        completed: true,
      );
      expect(done.fraction, 1);
      expect(done.resumeMs, 0);
    },
  );

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late _Android native;
  late _Client client;
  late Player player;
  final lesson = Lesson({
    ...catalog.first.json,
    'revision': 1,
    'previousChapterMs': null,
    'url':
        'https://github.com/ganeshapp/najimi-assets/releases/download/najimi-v1/${catalog.first.id}-r1.zip',
    'downloadBytes': _bytes.length,
    'sha256': sha256.convert(_bytes).toString(),
    'files': {'lesson.m4a': 4, 'reference/x.m4a': 2},
    'installedBytes': 6,
  });

  final update = Lesson({
    ...lesson.json,
    'revision': 2,
    'url': lesson.url.replaceFirst('-r1.zip', '-r2.zip'),
    'previousChapterMs': {
      for (final c in lesson.chapters)
        c['id']: switch (c['id']) {
          'listen' => 1320000,
          'switch' => 1440000,
          'recall' => 1560000,
          'closing' => 1740000,
          _ => c['startMs'],
        },
    },
  });

  Future<Player> open([Lesson? item]) async {
    final p = Player(
      directoryProvider: () async => root,
      clientFactory: () => client,
    );
    await p.initialize([item ?? lesson]);
    return p;
  }

  group('on-device lessons', () {
    setUp(() async {
      root = await Directory.systemTemp.createTemp('najimi-player-');
      native = _Android();
      client = _Client();
      messenger.setMockMethodCallHandler(lessonChannel, native.handle);
      SharedPreferences.setMockInitialValues({});
      native.bookmarks['${lesson.id}::review'] = {
        'positionMs': 15000,
        'durationMs': Session(lesson, Mode.review).durationMs,
        'revision': lesson.revision,
        'lastPlayed': 1700000000000,
        'completed': false,
      };
      player = await open();
    });
    tearDown(() async {
      player.dispose();
      messenger.setMockMethodCallHandler(lessonChannel, null);
      await root.delete(recursive: true);
    });

    test('the file and host rules accept every published lesson', () async {
      final published = catalog.where((l) => l.url.isNotEmpty);
      expect(published, isNotEmpty);
      for (final item in published) {
        // The tiny fake response deliberately fails the real size/hash check.
        // Reaching the first request requires a valid manifest and release URL.
        await player.download(item);
        expect(player.installed(item), isFalse, reason: item.id);
      }
      expect(
        client.requests.map((uri) => uri.toString()),
        published.map((l) => l.url),
      );
    });

    test('release redirects are checked before a second request', () async {
      client.redirect = 'https://example.com/fake.zip';
      await player.download(lesson);
      expect(client.requests.length, 1);
      expect(player.installed(lesson), isFalse);
      const target =
          'https://release-assets.githubusercontent.com/signed/1?token=xyz';
      client.redirect = target;
      await player.download(lesson);
      expect(client.requests.last.toString(), target);
      expect(player.installed(lesson), isTrue);
    });

    test('download progress, cold launch, remove, import and resume', () async {
      final progress = <double>[];
      player.addListener(() => progress.add(player.downloadProgress));
      await player.download(lesson);
      expect(client.requests.single.toString(), lesson.url);
      expect(progress, containsAllInOrder([2 / 6, 1.0]));
      expect(player.error, isEmpty);
      expect(player.installed(lesson), isTrue);
      player.dispose();
      player = await open();
      expect(player.installed(lesson), isTrue);
      await player.remove(lesson);
      expect(player.installed(lesson), isFalse);
      expect(player.bookmark(lesson, Mode.review).positionMs, 15000);
      await player.importArchive(lesson);
      expect(player.installed(lesson), isTrue);
      await player.play(lesson, mode: Mode.review);
      expect(player.activeFor(lesson, Mode.review), isTrue);
      expect(player.positionMs, 13000);
      expect(native.state['startMs'], Session(lesson, Mode.review).startMs);
      expect(player.bookmark(lesson).positionMs, 0);
      expect(player.bookmark(lesson, Mode.rehearsal).positionMs, 0);
      expect(
        player
            .bookmark(Lesson({...lesson.json, 'revision': 999}), Mode.review)
            .positionMs,
        0,
      );
    });

    test(
      'updated voices retain chapter progress and complete sessions',
      () async {
        player.dispose();
        const last = 1700000000000;
        for (final mode in Mode.values) {
          native.bookmarks['${lesson.id}::${mode.name}'] = {
            'positionMs': switch (mode) {
              Mode.guided => 1440000,
              Mode.rehearsal => 60000,
              Mode.review => 180000,
            },
            'durationMs': switch (mode) {
              Mode.guided => 1800000,
              Mode.rehearsal => 240000,
              Mode.review => 180000,
            },
            'revision': 1,
            'lastPlayed': last,
            'completed': mode == Mode.review,
          };
        }
        player = await open(update);
        expect(player.hasAudio(update), isFalse);
        final switchMs =
            update.chapters.firstWhere((c) => c['id'] == 'switch')['startMs']
                as int;
        final rehearsal = Session(update, Mode.rehearsal);
        final review = player.bookmark(update, Mode.review);
        expect(review.completed, isTrue);
        expect(review.revision, 2);
        expect(review.lastPlayed, last);
        expect(review.positionMs, Session(update, Mode.review).durationMs);
        expect(review.resumeMs, 0);
        expect(player.bookmark(update).positionMs, switchMs);
        expect(
          player.bookmark(update, Mode.rehearsal).positionMs,
          ((switchMs - rehearsal.startMs) / 2).round(),
        );
        await player.refresh();
        expect(player.bookmark(update).positionMs, switchMs);
        await player.download(update);
        await player.play(update);
        expect(native.state['revision'], 2);
        expect(player.positionMs, switchMs - 2000);
        expect(native.state['path'], endsWith('/${lesson.id}-r2/lesson.m4a'));
      },
    );

    test(
      'old recordings stay removable until a verified update replaces them',
      () async {
        await player.download(lesson);
        player.dispose();
        final old = Directory('${root.path}/lessons/${lesson.id}-r1');
        final future =
            await Directory('${root.path}/lessons/${lesson.id}-r3').create();
        player = await open(update);
        expect(player.needsUpdate(update), isTrue);
        expect(player.storedBytes(update), lesson.installedBytes);
        expect(player.installed(update), isFalse);
        await player.play(update);
        await player.playReference(update, 'reference/x.m4a');
        expect(native.calls.map((c) => c.method), isNot(contains('start')));
        expect(
          native.calls.map((c) => c.method),
          isNot(contains('playReference')),
        );
        native.archive = _bytes.reversed.toList();
        await player.importArchive(update);
        expect(player.error, contains('${update.id}-r2.zip'));
        expect(await old.exists(), isTrue);
        expect(player.needsUpdate(update), isTrue);
        await player.download(update);
        expect(client.requests.last.toString(), update.url);
        expect(player.installed(update), isTrue);
        expect(player.needsUpdate(update), isFalse);
        expect(player.storedBytes(update), update.installedBytes);
        expect(await old.exists(), isFalse);
        expect(await future.exists(), isTrue);
        // Simulate a process exit between installing the new recording
        // and retiring the previous one.
        await old.create();
        player.dispose();
        player = await open(update);
        expect(player.installed(update), isTrue);
        expect(await old.exists(), isFalse);
        expect(await future.exists(), isTrue);
      },
    );

    test(
      'removing old audio before updating preserves the new bookmark',
      () async {
        await player.importArchive(lesson);
        player.dispose();
        player = await open(update);
        final before = player.bookmark(update, Mode.review);
        expect(before.positionMs, isPositive);
        expect(before.revision, 2);
        await player.remove(update);
        expect(player.hasAudio(update), isFalse);
        expect(player.storedBytes(update), 0);
        expect(Directory('${root.path}/lessons').listSync(), isEmpty);
        player.dispose();
        player = await open(update);
        expect(
          player.bookmark(update, Mode.review).positionMs,
          before.positionMs,
        );
        await player.importArchive(update);
        expect(player.installed(update), isTrue);
      },
    );

    test(
      'a live background session reattaches without changing its bookmark date',
      () async {
        await player.importArchive(lesson);
        await player.play(lesson);
        player.dispose();
        const saved = 1700000001000;
        native.state.addAll({
          'lastPlayed': saved,
          'positionMs': 1200000,
          'playing': false,
        });
        player = await open();
        expect(player.activeFor(lesson, Mode.guided), isTrue);
        expect(player.playing, isFalse);
        expect(player.positionMs, 1200000);
        expect(player.bookmark(lesson).lastPlayed, saved);
        await player.resume();
        expect(player.positionMs, 1200000);
        native.state.addAll({
          'active': false,
          'playing': false,
          'positionMs': lesson.durationMs,
          'completed': true,
          'lastPlayed': saved + 600000,
        });
        await player.refresh();
        expect(player.bookmark(lesson).completed, isTrue);
        await player.play(lesson);
        expect(player.positionMs, 0);
        expect(player.completed, isFalse);
      },
    );

    test('reference clips leave the lesson paused at its bookmark', () async {
      await player.importArchive(lesson);
      await player.play(lesson, fromMs: 40000);
      expect(player.playing, isTrue);
      await player.jump(-5000);
      expect(player.positionMs, 35000);
      await player.jump(5000);
      expect(player.positionMs, 40000);
      final turn = lesson.timeline.firstWhere((step) => step['repeat'] == true);
      final end = turn['endMs'] as int;
      await player.seek(end - 1);
      expect(player.yourTurn, isTrue);
      expect(player.remainingMs, 1);
      await player.playReference(lesson, 'reference/x.m4a');
      await player.refresh();
      expect(player.playing, isFalse);
      expect(player.bookmark(lesson).positionMs, end - 1);
      await player.setSpeed(0.85);
      expect(player.playing, isFalse);
      await player.resume();
      expect(player.playing, isTrue);
      await player.remove(lesson);
      expect(player.active, isFalse);
      expect(player.bookmark(lesson).positionMs, end - 1);
      player.dispose();
      player = await open();
      expect(player.speed, 0.85);
    });

    test(
      'wrong hash or incomplete extraction never becomes playable',
      () async {
        native.archive = _bytes.reversed.toList();
        await player.importArchive(lesson);
        expect(player.error, isNotEmpty);
        expect(native.calls.any((c) => c.method == 'unpack'), isFalse);
        native.archive = _bytes;
        native.omitReference = true;
        await player.importArchive(lesson);
        expect(player.error, isNotEmpty);
        expect(player.installed(lesson), isFalse);
        expect(Directory('${root.path}/lessons').listSync(), isEmpty);
      },
    );

    test(
      'cancelling the picker releases the download slot without error',
      () async {
        native.pendingImport = Completer<bool>();
        final task = player.importArchive(lesson);
        await native.importStarted.future;
        expect(player.downloading(lesson), isTrue);
        player.cancelDownload();
        await task;
        expect(player.downloadId, isEmpty);
        expect(player.installed(lesson), isFalse);
        expect(player.error, isEmpty);
        await player.download(lesson);
        expect(player.installed(lesson), isTrue);
      },
    );

    test(
      'a truncated file is detected on launch and can be replaced',
      () async {
        await player.importArchive(lesson);
        final clip = root
            .listSync(recursive: true)
            .whereType<File>()
            .singleWhere((f) => f.path.endsWith('/reference/x.m4a'));
        await clip.writeAsBytes([]);
        player.dispose();
        player = await open();
        expect(player.installed(lesson), isFalse);
        await player.importArchive(lesson);
        expect(player.installed(lesson), isTrue);
        expect(await clip.length(), 2);
      },
    );

    test('unsafe member names and unrelated hosts are never fetched', () async {
      await player.download(
        Lesson({...lesson.json, 'url': 'https://example.com/lesson.zip'}),
      );
      expect(player.error, isNotEmpty);
      await player.download(
        Lesson({
          ...lesson.json,
          'files': {'lesson.m4a': 4, 'reference/../test.m4a': 2},
        }),
      );
      expect(player.error, isNotEmpty);
      expect(client.requests, isEmpty);
    });
  });
}
