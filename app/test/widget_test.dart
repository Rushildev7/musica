import 'package:flutter_test/flutter_test.dart';
import 'package:musica/data/models/track.dart';

void main() {
  test('Track formats artist display and duration', () {
    const track = Track(
      videoId: 'abc123',
      title: 'Test Song',
      artists: [ArtistRef(name: 'Artist One'), ArtistRef(name: 'Artist Two')],
      durationSeconds: 185,
    );

    expect(track.artistDisplay, 'Artist One, Artist Two');
    expect(track.formattedDuration, '3:05');
  });

  test('Track JSON round-trip preserves fields', () {
    const original = Track(
      videoId: 'xyz789',
      title: 'Midnight Drift',
      artists: [ArtistRef(id: 'a1', name: 'Synthwave')],
      durationText: '4:12',
    );
    final decoded = Track.fromJson(original.toJson());
    expect(decoded.videoId, original.videoId);
    expect(decoded.title, original.title);
    expect(decoded.artistDisplay, 'Synthwave');
    expect(decoded.formattedDuration, '4:12');
  });
}
