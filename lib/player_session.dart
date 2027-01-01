import 'model.dart';

enum Mode {
  guided('Guided learning'),
  rehearsal('Conversation rehearsal'),
  review('Short review');

  const Mode(this.label);
  final String label;
}

/// A window into the lesson's one continuous recording. The UI and bookmarks
/// use the window's zero-based clock; only the Android player needs its offset.
class Session {
  final Mode mode;
  final int startMs;
  final int endMs;
  int get durationMs => endMs - startMs;
  final List<Map<String, dynamic>> chapters;
  final List<Map<String, dynamic>> timeline;

  Session._(this.mode, this.startMs, this.endMs, this.chapters, this.timeline);

  factory Session(Lesson lesson, [Mode mode = Mode.guided]) {
    var start = 0, end = lesson.durationMs;
    if (mode != Mode.guided) {
      final markers = {
        for (final c in lesson.chapters) c['id'] as String: c['startMs'] as int,
      };
      final listen = markers['listen'] ?? markers['listening'];
      final recall = markers['recall'] ?? markers['transfer'];
      final closing = markers['closing'];
      if (listen == null ||
          recall == null ||
          closing == null ||
          !(0 <= listen &&
              listen < recall &&
              recall < closing &&
              closing <= lesson.durationMs)) {
        throw const FormatException('No short session is available.');
      }
      start = mode == Mode.rehearsal ? listen : recall;
      end = mode == Mode.rehearsal ? recall : closing;
    }
    final steps = <Map<String, dynamic>>[];
    var previous = start;
    for (final cue in lesson.timeline) {
      final at = cue['startMs'] as int;
      final stop = cue['endMs'] as int;
      if (stop <= start || at >= end) continue;
      final speechEnd = cue['speechEndMs'] as int;
      if (at < previous ||
          stop > end ||
          stop <= at ||
          speechEnd < at ||
          speechEnd > stop) {
        throw const FormatException('The session would cut a speaking turn.');
      }
      // The guided track can share its full transcript with the catalog.
      // Only a short session needs a second copy with rebased timestamps.
      steps.add(
        start == 0
            ? cue
            : {
              ...cue,
              'startMs': at - start,
              'speechEndMs': speechEnd - start,
              'endMs': stop - start,
            },
      );
      previous = stop;
    }
    if (steps.isEmpty || end <= start) {
      throw const FormatException('No recording is available.');
    }
    final chapters = <Map<String, dynamic>>[
      for (final chapter in lesson.chapters)
        if ((chapter['startMs'] as int) >= start &&
            (chapter['startMs'] as int) < end)
          {...chapter, 'startMs': (chapter['startMs'] as int) - start},
    ];
    return Session._(mode, start, end, chapters, steps);
  }

  int indexAt(int time) {
    var lo = 0, hi = timeline.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if ((timeline[mid]['startMs'] as int) <= time) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo == 0 ? 0 : lo - 1;
  }
}

class Bookmark {
  final int positionMs;
  final int durationMs;
  final int lastPlayed;
  final bool completed;
  final int revision;
  const Bookmark({
    this.positionMs = 0,
    this.durationMs = 0,
    this.lastPlayed = 0,
    this.completed = false,
    this.revision = 1,
  });

  double get fraction =>
      completed
          ? 1
          : durationMs <= 0
          ? 0
          : (positionMs / durationMs).clamp(0.0, 1.0);

  int get resumeMs => completed ? 0 : (positionMs - 2000).clamp(0, positionMs);

  /// Keep the learner in the same part of the same chapter when the speakers
  /// change. Rehearsal and review each store time relative to their own start.
  Bookmark retimed(Lesson lesson, Mode mode) {
    final short = mode == Mode.guided ? null : Session(lesson, mode);
    final chapters = short?.chapters ?? lesson.chapters;
    final duration = short?.durationMs ?? lesson.durationMs;
    final old = lesson.previousChapterMs;
    final offset = short == null ? 0 : old[chapters.first['id']]!;
    var oldStart = 0, newStart = 0;
    var oldEnd = durationMs, newEnd = duration;
    for (final chapter in chapters) {
      final prior = old[chapter['id']];
      if (prior == null) continue;
      final before = prior - offset;
      final after = chapter['startMs'] as int;
      if (before <= oldStart || before >= durationMs) continue;
      if (positionMs < before) {
        oldEnd = before;
        newEnd = after;
        break;
      }
      oldStart = before;
      newStart = after;
    }
    final fraction =
        oldEnd == oldStart
            ? 0.0
            : (positionMs - oldStart) / (oldEnd - oldStart);
    return Bookmark(
      positionMs:
          completed
              ? duration
              : newStart + ((newEnd - newStart) * fraction).round(),
      durationMs: duration,
      completed: completed,
      lastPlayed: lastPlayed,
      revision: lesson.revision,
    );
  }

  factory Bookmark.fromMap(Map raw) {
    int number(String key) =>
        raw[key] is int && (raw[key] as int) >= 0 ? raw[key] as int : 0;
    final duration = number('durationMs');
    return Bookmark(
      durationMs: duration,
      positionMs: number('positionMs').clamp(0, duration),
      lastPlayed: number('lastPlayed'),
      completed: raw['completed'] == true,
      revision: number('revision'),
    );
  }
}
