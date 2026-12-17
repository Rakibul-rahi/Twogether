import 'dart:async';

/// A stream that remembers its latest value and hands it to anyone who starts listening later. Used for the
/// partner's media stream: it can arrive before the call screen is listening, and a plain broadcast stream
/// would drop it for good (the picture would stay blank while the sound works).
class LatestValue<T> {
  final _controller = StreamController<T>.broadcast();
  T? _latest;
  var _has = false;

  void add(T value) {
    _latest = value;
    _has = true;
    if (!_controller.isClosed) _controller.add(value);
  }

  /// The latest value first (if there is one), then every new one.
  Stream<T> get stream => Stream<T>.multi((out) {
    if (_has) out.add(_latest as T);
    final sub = _controller.stream.listen(out.add, onDone: out.close);
    out.onCancel = sub.cancel;
  });

  Future<void> close() => _controller.close();
}
