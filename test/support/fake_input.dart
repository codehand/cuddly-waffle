import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';

/// Stands in for the native sampler: one sample a second, and one at every
/// front app change carrying the app being left, from counters the test
/// moves — exactly what macos/Runner/InputActivitySampler.swift produces.
class FakeInputSampler {
  FakeInputSampler({DateTime Function()? now}) : _now = now ?? AppClock.now;

  final DateTime Function() _now;

  /// The bundle path samples carry until [front] changes it.
  String? frontPath;

  /// Whether samples carry the locked flag, until [lock] or [unlock]
  /// changes it.
  bool isLocked = false;

  /// Where sample generation has got to; the first use starts the seconds.
  DateTime? _sampledUpTo;

  final List<_Happening> _script = [];
  final List<InputSample> _pending = [];

  int _keyDown = 0;
  int _leftDown = 0;
  int _rightDown = 0;
  int _otherDown = 0;
  int _moved = 0;
  int _draggedLeft = 0;
  int _draggedRight = 0;
  int _scroll = 0;

  /// [count] key presses at [at].
  void keys(DateTime at, [int count = 1]) =>
      _add(at, (s) => s._keyDown += count);

  void clicks(DateTime at, {int left = 1, int right = 0, int other = 0}) =>
      _add(at, (s) {
        s._leftDown += left;
        s._rightDown += right;
        s._otherDown += other;
      });

  void moves(DateTime at, [int count = 1]) =>
      _add(at, (s) => s._moved += count);

  void drags(DateTime at, [int count = 1]) =>
      _add(at, (s) => s._draggedLeft += count);

  void scrolls(DateTime at, [int count = 1]) =>
      _add(at, (s) => s._scroll += count);

  /// The front app changes at [at]: an extra sample still carries the app
  /// being left, as the native sampler takes one at the activation moment.
  /// Before anything was sampled it only sets the starting value.
  void front(DateTime at, String? path) {
    if (_sampledUpTo == null && _script.isEmpty) {
      frontPath = path;
      return;
    }
    _add(at, (s) => s.frontPath = path, isFrontChange: true);
  }

  /// The screen locks at [at]: samples from then on carry the locked flag,
  /// as the native sampler reads it with every sample.
  void lock(DateTime at) => _add(at, (s) => s.isLocked = true);

  /// The screen unlocks at [at].
  void unlock(DateTime at) => _add(at, (s) => s.isLocked = false);

  /// The event system restarted: every counter begins again at zero.
  void restart(DateTime at) => _add(at, (s) {
    s._keyDown = 0;
    s._leftDown = 0;
    s._rightDown = 0;
    s._otherDown = 0;
    s._moved = 0;
    s._draggedLeft = 0;
    s._draggedRight = 0;
    s._scroll = 0;
  });

  /// One key press a second, from [from] for [time].
  void typing(DateTime from, Duration time) {
    for (var i = 0; i < time.inSeconds; i++) {
      keys(from.add(Duration(seconds: i)));
    }
  }

  /// One mouse movement a second, from [from] for [time].
  void mousing(DateTime from, Duration time) {
    for (var i = 0; i < time.inSeconds; i++) {
      moves(from.add(Duration(seconds: i)));
    }
  }

  void _add(DateTime at, void Function(FakeInputSampler) apply,
      {bool isFrontChange = false}) {
    _sampledUpTo ??= at;
    _script.add(_Happening(at, apply, isFrontChange: isFrontChange));
    _script.sort((a, b) => a.at.compareTo(b.at));
  }

  /// What the channel would hand over: the samples up to now, oldest first.
  /// An [InputSampleSource] for InputActivityService.
  Future<List<InputSample>> take() async {
    _generateUntil(_now());
    final out = [..._pending];
    _pending.clear();
    return out;
  }

  void _generateUntil(DateTime now) {
    var at = _sampledUpTo ??= now;
    while (!at.isAfter(now.subtract(const Duration(seconds: 1)))) {
      at = at.add(const Duration(seconds: 1));
      _applyScriptUpTo(at);
      _emit(at);
    }
    _sampledUpTo = at;
  }

  /// Applies what happened before [at]: an event at the tick's own instant
  /// belongs to the next sample, as a read at the same moment would race it.
  void _applyScriptUpTo(DateTime at) {
    while (_script.isNotEmpty && _script.first.at.isBefore(at)) {
      final happening = _script.removeAt(0);
      if (happening.isFrontChange) {
        // The sample at the switch moment, with the app being left.
        _emit(happening.at);
      }
      happening.apply(this);
    }
  }

  void _emit(DateTime at) => _pending.add(InputSample(
        time: at,
        appPath: frontPath,
        locked: isLocked,
        keyDown: _keyDown,
        leftMouseDown: _leftDown,
        rightMouseDown: _rightDown,
        otherMouseDown: _otherDown,
        mouseMoved: _moved,
        leftMouseDragged: _draggedLeft,
        rightMouseDragged: _draggedRight,
        scrollWheel: _scroll,
      ));
}

class _Happening {
  const _Happening(this.at, this.apply, {required this.isFrontChange});

  final DateTime at;
  final void Function(FakeInputSampler) apply;
  final bool isFrontChange;
}
