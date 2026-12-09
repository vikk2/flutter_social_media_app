import 'package:flutter/foundation.dart';
import 'package:kaifinn_mobile/config/album_color.dart';
import 'package:just_audio/just_audio.dart';
import 'package:kaifinn_mobile/models/music.dart';

/// The app's ONE audio player, mirroring the web's usePlayer.
///
/// A singleton rather than something a screen owns: playback has to survive
/// leaving the music tab, and a per-screen player would stop the moment you
/// navigated away. A ChangeNotifier so the mini bar and the now-playing sheet
/// can both listen without either owning it.
class MusicPlayer extends ChangeNotifier {
  MusicPlayer._() {
    _audio.playerStateStream.listen((state) {
      // at the end of a track, walk the queue rather than stopping
      if (state.processingState == ProcessingState.completed) {
        next();
      }
      notifyListeners();
    });
    _audio.positionStream.listen((_) => notifyListeners());
    _audio.durationStream.listen((_) => notifyListeners());
  }

  static final MusicPlayer instance = MusicPlayer._();

  final AudioPlayer _audio = AudioPlayer();

  Song? _current;
  List<Song> _queue = [];

  /// A track whose file is missing — the row says so instead of silently doing
  /// nothing, since most of the library has no audio.
  int? _failedId;

  Song? get current => _current;
  int? get failedId => _failedId;
  bool get isPlaying => _audio.playing;
  Duration get position => _audio.position;
  Duration get duration => _audio.duration ?? Duration.zero;
  double get volume => _audio.volume;

  bool isCurrent(Song song) => _current?.id == song.id;

  /// Starts [song], taking the list it came from as the queue so next and
  /// previous walk the run you tapped into. Playing the track that is already
  /// loaded toggles it rather than restarting from zero.
  Future<void> play(Song song, {List<Song>? queue}) async {
    if (queue != null) {
      _queue = List.of(queue);
    } else if (!_queue.any((s) => s.id == song.id)) {
      _queue = [song];
    }

    if (_current?.id == song.id) {
      await toggle();
      return;
    }

    _current = song;
    _failedId = null;
    notifyListeners();

    // Decode the cover's colour NOW, while the user is still looking at the
    // list. Doing it when the now-playing screen opens puts a JPEG decode in
    // the middle of a route transition, which is exactly where a dropped frame
    // is most visible.
    AlbumColor.fromAsset(song.coverUrl);

    final asset = song.audioUrl;
    // no audio for this track at all — say so rather than pointing the player
    // at nothing
    if (asset == null || asset.isEmpty) {
      _failedId = song.id;
      notifyListeners();
      return;
    }

    try {
      await _audio.setAsset(asset);
      await _audio.play();
    } catch (_) {
      _failedId = song.id;
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (_current == null) return;
    _audio.playing ? await _audio.pause() : await _audio.play();
    notifyListeners();
  }

  /// Wraps, so the end of the queue rolls back to the top rather than stopping.
  Future<void> next() async {
    if (_queue.isEmpty) return;
    final index = _indexOfCurrent();
    await play(_queue[(index + 1) % _queue.length]);
  }

  /// Restarts the track first, the way every player does: previous means "back
  /// to the start" until you are a few seconds in.
  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_audio.position.inSeconds > 3) {
      await _audio.seek(Duration.zero);
      return;
    }
    final index = _indexOfCurrent();
    await play(_queue[(index - 1 + _queue.length) % _queue.length]);
  }

  Future<void> seek(Duration to) async {
    await _audio.seek(to);
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    await _audio.setVolume(value.clamp(0, 1));
    notifyListeners();
  }

  /// Closes the player: stops the audio and clears the bar off the screen.
  Future<void> stop() async {
    await _audio.stop();
    _current = null;
    _queue = [];
    _failedId = null;
    notifyListeners();
  }

  int _indexOfCurrent() {
    if (_current == null) return -1;
    return _queue.indexWhere((s) => s.id == _current!.id);
  }
}
