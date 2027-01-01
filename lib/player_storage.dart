import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'model.dart';

const lessonChannel = MethodChannel('in.gapp.najimi/player');

/// The catalog is part of the signed APK. A lesson is visible only after the
/// expected ZIP, every archive member, and the completion marker reach disk.
class LessonStore {
  LessonStore(
    this._changed,
    this._report, {
    Future<Directory> Function()? directory,
    HttpClient Function()? client,
  }) : _directory = directory ?? getApplicationSupportDirectory,
       _client = client ?? HttpClient.new;

  final Future<Directory> Function() _directory;
  final HttpClient Function() _client;
  final void Function() _changed;
  final void Function(String) _report;
  final _local = <String, String>{};
  // An earlier edition still uses space, but its timing must never be used
  // for the current captions or reference clips.
  final _previous = <String, ({Directory folder, int bytes})>{};
  final _id = RegExp(r'^[a-z0-9-]{1,64}$');
  final _reference = RegExp(r'^reference/[a-z0-9_-]+\.m4a$');
  static const _limit = 300000000;
  static const _timeout = Duration(seconds: 30);
  HttpClient? _network;
  bool _cancelled = false;
  bool _committing = false;
  bool _disposed = false;
  Future<void>? _opening;
  late final String _root;

  String downloadId = '';
  String stage = '';
  double progress = 0;

  bool installed(Lesson l) => _local[l.id] == l.sha256;
  bool hasAudio(Lesson l) => installed(l) || _previous.containsKey(l.id);
  int storedBytes(Lesson l) =>
      (installed(l) ? l.installedBytes : 0) + (_previous[l.id]?.bytes ?? 0);
  String _folder(Lesson l) => '${l.id}-r${l.revision}';

  String path(Lesson l, String file) {
    if (!installed(l) ||
        !l.files.containsKey(file) ||
        (file != 'lesson.m4a' && !_reference.hasMatch(file))) {
      throw const FormatException('Audio unavailable.');
    }
    return '$_root/${_folder(l)}/$file';
  }

  void _validate(Lesson l) {
    if (!_id.hasMatch(l.id) ||
        l.revision < 1 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(l.sha256) ||
        l.downloadBytes <= 0 ||
        l.downloadBytes > _limit ||
        l.installedBytes <= 0 ||
        l.installedBytes > _limit ||
        !l.files.containsKey('lesson.m4a') ||
        l.files.length > 1000 ||
        l.files.entries.any(
          (e) =>
              e.value <= 0 ||
              e.key != 'lesson.m4a' &&
                  e.key != 'reference.json' &&
                  !_reference.hasMatch(e.key),
        ) ||
        l.files.values.fold<int>(0, (sum, value) => sum + value) !=
            l.installedBytes) {
      throw const FormatException('Invalid lesson archive.');
    }
  }

  Future<void> open(List<Lesson> lessons) => _opening ??= _scan(lessons);
  Future<void> _scan(List<Lesson> lessons) async {
    _root = '${(await _directory()).path}/lessons';
    final root = await Directory(_root).create(recursive: true);
    final folders = {for (final l in lessons) _folder(l): l};
    final previous = {
      for (final l in lessons)
        if (l.previousChapterMs.isNotEmpty) '${l.id}-r${l.revision - 1}': l,
    };
    await for (final entry in root.list(followLinks: false)) {
      final name = entry.path.split('/').last;
      if (name.endsWith('.part') ||
          name.endsWith('.staging') ||
          name.endsWith('.removing')) {
        await _cleanup(entry);
        continue;
      }
      if (entry is! Directory) continue;
      final old = previous[name];
      if (old != null) {
        var bytes = 0;
        try {
          await for (final file in entry.list(
            recursive: true,
            followLinks: false,
          )) {
            if (file is File && !file.path.endsWith('/complete')) {
              bytes += await file.length();
            }
          }
        } on FileSystemException {
          // A partial recording can still be removed or replaced.
        }
        _previous[old.id] = (folder: entry, bytes: bytes);
        continue;
      }
      final l = folders[name];
      if (l == null) continue;
      try {
        _validate(l);
        final marker = await File('${entry.path}/complete').readAsString();
        if (marker == l.sha256 && await _allFiles(l, entry)) {
          _local[l.id] = marker;
        }
      } on FileSystemException {
        // A partial installation may be replaced without losing the bookmark.
      } on FormatException {
        // An invalid folder never blocks other lessons.
      }
    }
    // Recover a completed update interrupted just after the atomic rename.
    for (final id in _local.keys) {
      await _retirePrevious(id);
    }
  }

  Future<bool> _allFiles(Lesson l, Directory directory) async {
    // Check one lesson at a time, in parallel across its pronunciation files.
    // This keeps a large offline library from queuing thousands of I/O calls.
    final checks = await Future.wait(
      l.files.entries.map((item) async {
        final stat = await FileStat.stat('${directory.path}/${item.key}');
        return stat.type == FileSystemEntityType.file &&
            stat.size == item.value;
      }),
    );
    return checks.every((ok) => ok);
  }

  void _stage(String value) {
    stage = value;
    if (!_disposed) _changed();
  }

  bool get _abort => _disposed || _cancelled;

  Future<void> _fetch(Lesson lesson, File part) async {
    var uri = Uri.parse(lesson.url);
    final names = uri.pathSegments;
    if (uri.host != 'github.com' ||
        names.length != 6 ||
        names.first != 'ganeshapp' ||
        !{'najimi-assets', 'teum-assets'}.contains(names[1]) ||
        names[2] != 'releases' ||
        names[3] != 'download' ||
        !names.last.endsWith('.zip')) {
      throw const FormatException('Unexpected lesson URL.');
    }
    final http = _client()..connectionTimeout = const Duration(seconds: 18);
    _network = http;
    for (var hop = 0; hop < 6; hop++) {
      if (_abort) return;
      if (uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          uri.port != 443 ||
          !(uri.host == 'github.com' ||
              uri.host.endsWith('.githubusercontent.com') ||
              uri.host ==
                  'github-production-release-asset-2e65be.s3.amazonaws.com')) {
        throw const FormatException('Unexpected lesson host.');
      }
      final request = await http.getUrl(uri).timeout(_timeout);
      request.followRedirects = false;
      final response = await request.close().timeout(_timeout);
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) {
          throw const HttpException('No download location.');
        }
        uri = uri.resolve(location);
        await response.drain<void>().timeout(_timeout);
        continue;
      }
      if (response.statusCode != 200) {
        throw const HttpException('Lesson unavailable.');
      }
      if (response.contentLength > lesson.downloadBytes) {
        throw const FormatException('Unexpected archive size.');
      }
      final file = await part.open(mode: FileMode.write);
      var received = 0;
      try {
        await for (final chunk in response.timeout(_timeout)) {
          if (_abort) return;
          received += chunk.length;
          if (received > lesson.downloadBytes) {
            throw const FormatException('Archive too large.');
          }
          await file.writeFrom(chunk);
          final fraction = received / lesson.downloadBytes;
          if (fraction >= progress + .01 || fraction == 1) {
            progress = fraction;
            if (!_disposed) _changed();
          }
        }
        await file.flush();
      } finally {
        await file.close();
      }
      return;
    }
    throw const HttpException('Too many redirects.');
  }

  Future<void> acquire(Lesson l, {required bool local}) async {
    if (_disposed || downloadId == l.id || installed(l)) return;
    if (downloadId.isNotEmpty) {
      _report('Finish or cancel the current download first.');
      return;
    }
    _cancelled = false;
    progress = 0;
    downloadId = l.id;
    _stage(local ? 'Choose a ZIP' : 'Downloading');
    File? part;
    Directory? staging;
    try {
      _validate(l);
      await _opening;
      if (_abort) return;
      final base = '$_root/${_folder(l)}';
      part = File('$base.part');
      staging = Directory('$base.staging');
      if (local) {
        final chosen = await lessonChannel.invokeMethod<bool>('import', {
          'path': part.path,
          'size': l.downloadBytes,
        });
        if (chosen != true) return;
        progress = 1;
      } else {
        await _fetch(l, part);
      }
      if (_abort) return;
      _stage('Checking audio');
      if (await part.length() != l.downloadBytes ||
          (await sha256.bind(part.openRead()).first).toString() != l.sha256) {
        throw const FormatException('The archive does not match this lesson.');
      }
      if (_abort) return;
      _stage('Unpacking');
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create();
      if (_abort) return;
      final unpacked = await lessonChannel.invokeMethod<bool>('unpack', {
        'path': part.path,
        'destination': staging.path,
        'files': l.files,
      });
      if (_abort) return;
      if (unpacked != true || !await _allFiles(l, staging)) {
        throw const FormatException('The recording is incomplete.');
      }
      await File(
        '${staging.path}/complete',
      ).writeAsString(l.sha256, flush: true);
      if (_abort) return;
      _committing = true;
      final destination = Directory(base);
      if (await destination.exists()) await destination.delete(recursive: true);
      await staging.rename(base);
      _local[l.id] = l.sha256;
      await _retirePrevious(l.id);
    } catch (e) {
      if (!_abort) {
        if (local) {
          final filename = Uri.parse(l.url).pathSegments.last;
          _report(
            'Choose $filename and check your free space.',
          );
        } else if (e is TlsException) {
          _report(
            'Couldn’t verify the secure connection. Try another network or import the ZIP.',
          );
        } else if (e is SocketException || e is TimeoutException) {
          _report(
            'GitHub didn’t respond. Check your connection or import the ZIP.',
          );
        } else if (e is FormatException) {
          _report('This download didn’t match the lesson. Please try again.');
        } else if (e is FileSystemException || e is PlatformException) {
          _report(
            'Couldn’t save the lesson. Check your free space and try again.',
          );
        } else {
          _report(
            'Couldn’t download the lesson. Check your connection or import its ZIP.',
          );
        }
      }
    } finally {
      _network?.close(force: true);
      _network = null;
      await _cleanup(part);
      await _cleanup(staging);
      _committing = false;
      downloadId = '';
      progress = 0;
      _stage('');
    }
  }

  Future<void> _cleanup(FileSystemEntity? file) async {
    try {
      if (file != null && await file.exists()) {
        await file.delete(recursive: true);
      }
    } on FileSystemException {
      // Retry transient files on next startup.
    }
  }

  void cancel() {
    if (_committing || downloadId.isEmpty || _cancelled) return;
    _cancelled = true;
    _network?.close(force: true);
    if (stage == 'Unpacking' || stage == 'Choose a ZIP') {
      unawaited(_cancelNative());
    }
    _stage('Cancelling');
  }

  Future<void> _cancelNative() async {
    try {
      await lessonChannel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The picker may already be closed.
    } on MissingPluginException {
      // No platform worker to interrupt.
    }
  }

  Future<void> _discard(Directory folder) async {
    if (await folder.exists()) {
      final trash = Directory('${folder.path}.removing');
      await _cleanup(trash);
      await folder.rename(trash.path);
      await _cleanup(trash);
    }
  }

  Future<void> _retirePrevious(String id) async {
    final old = _previous[id];
    if (old == null) return;
    try {
      await _discard(old.folder);
      _previous.remove(id);
    } on FileSystemException {
      // Keep the old bytes visible in Downloads and retry on the next launch.
    }
  }

  Future<void> remove(Lesson l) async {
    if (!hasAudio(l)) return;
    _validate(l);
    final old = _previous[l.id];
    if (old != null) {
      await _discard(old.folder);
      _previous.remove(l.id);
    }
    if (installed(l)) {
      await _discard(Directory('$_root/${_folder(l)}'));
      _local.remove(l.id);
    }
    if (!_disposed) _changed();
  }

  void dispose() {
    _disposed = true;
    cancel();
  }
}
