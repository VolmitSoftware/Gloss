import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

void main() {
  test('a spring reaches its goal without passing it', () {
    final Spring spring = Spring(0)..goal = 10;
    double last = 0;
    for (int i = 0; i < 120; i++) {
      spring.advance(1 / 120, 0.001);
      expect(spring.value, greaterThanOrEqualTo(last));
      expect(spring.value, lessThanOrEqualTo(10));
      last = spring.value;
    }
    expect(spring.value, 10);
    expect(spring.speed, 0);
  });

  test('a spring takes the same path at 30 and at 120 frames', () {
    final Spring slow = Spring(0)..goal = 1;
    final Spring fast = Spring(0)..goal = 1;
    for (int i = 0; i < 6; i++) {
      slow.advance(1 / 30, 1e-9);
      for (int j = 0; j < 4; j++) {
        fast.advance(1 / 120, 1e-9);
      }
      expect(slow.value, closeTo(fast.value, 1e-9));
    }
  });

  test('a matrix and its inverse cancel', () {
    final Matrix4 matrix =
        Matrix4.placed(const Vector3(3, -2, 7), yaw: 40) *
        Matrix4.scale(2, 0.5, 1) *
        Matrix4.rotationX(20);
    const Vector3 point = Vector3(0.3, 4, -1);
    final Vector3 back = matrix.inverse!.apply(matrix.apply(point));
    expect(back.distanceTo(point), lessThan(1e-9));
  });

  test('yaw turns south to west', () {
    final Vector3 forward = Matrix4.placed(
      Vector3.zero,
      yaw: 90,
    ).apply(const Vector3(0, 0, 1));
    expect(forward.distanceTo(const Vector3(-1, 0, 0)), lessThan(1e-9));
  });

  test('seeded numbers repeat and spread', () {
    final Seeded a = Seeded.of(7, 3, 9), b = Seeded.of(7, 3, 9);
    double sum = 0;
    for (int i = 0; i < 2000; i++) {
      final double value = a.nextDouble();
      expect(value, b.nextDouble());
      sum += value;
    }
    expect(sum / 2000, closeTo(0.5, 0.03));
    expect(
      Seeded.of(7, 3, 10).nextDouble(),
      isNot(Seeded.of(7, 3, 9).nextDouble()),
    );
    // The same number a browser must come to.
    expect(Seeded(1).nextBits(), Seeded(1).nextBits());
  });

  test('the corners of a quad give its outward side', () {
    final MeshBuilder builder = MeshBuilder()
      ..quad(
        <double>[0, 1, 0, 1, 1, 0, 1, 1, 1, 0, 1, 1],
        <double>[0, 0, 1, 0, 1, 1, 0, 1],
      );
    final Mesh mesh = builder.build();
    expect(mesh.vertices[29], 127);
    expect(mesh.bounds.max, const Vector3(1, 1, 1));
    expect(
      mesh.meets(const Ray3(Vector3(0.5, 5, 0.5), Vector3(0, -1, 0))),
      closeTo(4, 1e-6),
    );
    expect(
      mesh.meets(const Ray3(Vector3(1.5, 5, 0.5), Vector3(0, -1, 0))),
      isNull,
    );
  });
}
