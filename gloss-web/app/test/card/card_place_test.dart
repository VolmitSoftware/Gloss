/// Where the pixels of a card lie before the eyes, and how it goes after them.
library;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/logic/cards/card_place.dart';
import 'package:test/test.dart';

const Vector3 _block = Vector3(0.5, 0.5, 0.5);
const Vector3 _eyes = Vector3(0.5, 0.5, 3.5);

Eye _eye({Vector3 at = _eyes, double yaw = 180, double pitch = 0}) =>
    Eye(at, yaw: yaw, pitch: pitch);

CardPlace _follow(
  CardTrail trail,
  Eye eye,
  double ticks, {
  bool plays = true,
  double scale = .65,
}) =>
    trail.follow(eye, _block, documentScale: scale, ticks: ticks, plays: plays);

void main() {
  group('a pixel', () {
    final CardPlace place = _follow(CardTrail(), _eye(), 0);

    test('is as large as the recording shows it', () {
      expect(place.pixel, closeTo(.0040625, 1e-9));
      // A chest of 176 pixels was 364 of 1920 wide in a client at 70 degrees.
      final double wide = place.at(88, 0, 0).x - place.at(-88, 0, 0).x;
      expect(wide.abs() / 1.5 * 771, closeTo(367, 1));
    });

    test('lies right and up from the middle of the view', () {
      expect(place.at(0, 0, 0).z, closeTo(2, 1e-9));
      expect(place.at(10, 0, 0).x, closeTo(.5 + .040625, 1e-9));
      expect(place.at(0, 10, 0).y, closeTo(.5 + .040625, 1e-9));
    });

    test('comes four hundredths nearer with each layer, and no larger', () {
      expect(place.at(0, 0, 5).z, closeTo(3.5 - 1.5 * .8, 1e-9));
      expect(place.shrink(5), closeTo(.8, 1e-9));
      final double seen = (place.at(10, 0, 5).x - .5) / (1.5 * .8);
      expect(seen, closeTo((place.at(10, 0, 0).x - .5) / 1.5, 1e-9));
    });
  });

  group('the card goes after the eyes', () {
    test('at once while the clock stands', () {
      final CardTrail trail = CardTrail();
      _follow(trail, _eye(), 0, plays: false);
      final CardPlace next = _follow(trail, _eye(yaw: 190), 0, plays: false);
      expect(next.pose.yaw, 190);
    });

    test('within one tick of the server while it runs', () {
      final CardTrail trail = CardTrail();
      _follow(trail, _eye(), 10);
      // The server has not looked again yet.
      expect(_follow(trail, _eye(yaw: 190), 10.5).pose.yaw, 180);
      expect(_follow(trail, _eye(yaw: 190), 11).pose.yaw, 180);
      expect(_follow(trail, _eye(yaw: 190), 11.5).pose.yaw, 185);
      expect(_follow(trail, _eye(yaw: 190), 12).pose.yaw, 190);
    });

    test('not for less than half a degree or two hundredths of a block', () {
      final CardTrail trail = CardTrail();
      _follow(trail, _eye(), 0);
      expect(_follow(trail, _eye(yaw: 180.4), 2).pose.yaw, 180);
      expect(
        _follow(
          trail,
          _eye(at: _eyes + const Vector3(.01, 0, 0)),
          4,
        ).pose.eye.x,
        .5,
      );
      expect(_follow(trail, _eye(yaw: 180.6), 6).pose.yaw, 180);
      expect(_follow(trail, _eye(yaw: 180.6), 7).pose.yaw, 180.6);
    });

    test('the short way over south', () {
      final CardTrail trail = CardTrail();
      _follow(trail, _eye(yaw: 359), 0);
      _follow(trail, _eye(yaw: 1), 1);
      expect(_follow(trail, _eye(yaw: 1), 1.5).pose.yaw % 360, 0);
    });

    test('from the start when the clock goes back', () {
      final CardTrail trail = CardTrail();
      _follow(trail, _eye(), 100);
      expect(_follow(trail, _eye(yaw: 200), 3).pose.yaw, 200);
    });
  });

  test('its scale changes in steps of two hundredths', () {
    final CardTrail trail = CardTrail();
    // Nearer than the comfortable distance it shrinks.
    Eye at(double away) => _eye(at: Vector3(.5, .5, .5 + away));
    double scale(double away, double ticks) =>
        _follow(trail, at(away), ticks).scale;
    expect(scale(1.62, 0), closeTo(.65 / 1.5, 1e-9));
    expect(scale(1.63, 1), closeTo(.65 / 1.5, 1e-9));
    expect(scale(1.70, 2), closeTo(.65 * 1.08 / 1.5, 1e-9));
  });
}
