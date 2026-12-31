/// Tracks whether a coaching video or live class is currently playing.
class VideoPlayback {
  VideoPlayback._();

  static final Set<Object> _playing = <Object>{};

  static bool get isPlaying => _playing.isNotEmpty;

  static void setPlaying(Object token, bool playing) {
    if (playing) {
      _playing.add(token);
    } else {
      _playing.remove(token);
    }
  }
}
