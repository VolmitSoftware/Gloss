import 'package:gloss_editor/logic/surface_line.dart';
import 'package:gloss_editor/logic/surface_queue.dart';
import 'package:gloss_editor/logic/surface_run.dart';
import 'package:test/test.dart';

/// Names that `SurfaceQueueTest`, `TitleTriggerTest` and `HudComposerTest` use
/// for the same cases.
void main() {
  SurfaceRequest<String> request(
    String purpose, {
    String? content,
    int priority = 0,
    int duration = 20,
    SurfacePolicy policy = const SurfacePolicy(),
  }) => SurfaceRequest<String>(
    purpose: purpose,
    content: content ?? purpose,
    priority: priority,
    durationTicks: duration,
    policy: policy,
    value: purpose,
  );

  group('delivery', () {
    test('what is missing or not allowed starts as Gloss starts it', () {
      final SurfacePolicy policy = SurfacePolicy.fromJson(<String, Object?>{
        'mode': 'queue',
        'preempt': 'sometimes',
        'maxPending': 0,
      });
      expect(policy.mode, 'queue');
      expect(policy.preempt, 'always');
      expect(policy.maxPending, 32);
      expect(SurfacePolicy.fromJson(null).mode, 'replace');
      expect(SurfacePolicy.fromJson(null).expireTicks, 1200);
    });

    test('a new one takes the place at once', () {
      final SurfaceQueue<String> queue = SurfaceQueue<String>();
      expect(queue.offer(request('a'), 0), SurfaceOutcome.started);
      expect(queue.offer(request('b'), 5), SurfaceOutcome.started);
      expect(queue.advance(24)?.request.value, 'b');
      expect(queue.advance(25), isNull);
    });

    test('one that may not push waits, then runs its own time', () {
      const SurfacePolicy waits = SurfacePolicy(
        mode: 'queue',
        preempt: 'never',
      );
      final SurfaceQueue<String> queue = SurfaceQueue<String>();
      expect(queue.offer(request('a'), 0), SurfaceOutcome.started);
      expect(
        queue.offer(request('b', policy: waits), 5),
        SurfaceOutcome.queued,
      );
      expect(queue.advance(20)?.request.value, 'b');
      expect(queue.advance(20)?.endsAt, 40);
    });

    test('only a higher one pushes', () {
      const SurfacePolicy higher = SurfacePolicy(preempt: 'higher');
      final SurfaceQueue<String> queue = SurfaceQueue<String>()
        ..offer(request('a', priority: 10), 0);
      expect(
        queue.offer(request('b', priority: 10, policy: higher), 1),
        SurfaceOutcome.rejected,
      );
      expect(
        queue.offer(request('c', priority: 11, policy: higher), 2),
        SurfaceOutcome.started,
      );
    });

    test('cooldown, double and full queue refuse', () {
      const SurfacePolicy strict = SurfacePolicy(
        mode: 'queue',
        preempt: 'never',
        maxPending: 1,
        cooldownTicks: 10,
        deduplicate: 'content',
      );
      final SurfaceQueue<String> queue = SurfaceQueue<String>();
      SurfaceOutcome offer(String purpose, String content, int tick) =>
          queue.offer(request(purpose, content: content, policy: strict), tick);
      expect(offer('a', 'one', 0), SurfaceOutcome.started);
      expect(offer('a', 'two', 9), SurfaceOutcome.cooldown);
      expect(offer('b', 'one', 9), SurfaceOutcome.duplicate);
      expect(offer('b', 'two', 9), SurfaceOutcome.queued);
      expect(offer('c', 'three', 9), SurfaceOutcome.rejected);
    });

    test('the oldest one makes room, and one that waits too long goes', () {
      const SurfacePolicy policy = SurfacePolicy(
        mode: 'queue',
        preempt: 'never',
        maxPending: 1,
        overflow: 'drop-oldest',
        expireTicks: 15,
      );
      final SurfaceQueue<String> queue = SurfaceQueue<String>()
        ..offer(request('a'), 0)
        ..offer(request('b', policy: policy), 1);
      expect(
        queue.offer(request('c', policy: policy), 2),
        SurfaceOutcome.queued,
      );
      expect(queue.pendingCount, 1);
      expect(queue.advance(20), isNull);
    });
  });

  group('a surface that is sent again', () {
    test('begins anew at once', () {
      final SurfaceRun run = SurfaceRun(ticks: 60)
        ..send(0)
        ..send(25);
      expect(run.shownSince(24), 0);
      expect(run.shownSince(25), 25);
      expect(run.shownSince(85), isNull);
      expect(run.length, 105);
    });

    test('waits for the end of the first', () {
      final SurfaceRun run =
          SurfaceRun(
              ticks: 60,
              policy: const SurfacePolicy(mode: 'queue', preempt: 'never'),
            )
            ..send(0)
            ..send(25);
      expect(run.shownSince(59), 0);
      expect(run.shownSince(60), 60);
      expect(run.length, 140);
      expect(run.answers.last.outcome, SurfaceOutcome.queued);
    });

    test('is refused while it rests', () {
      final SurfaceRun run =
          SurfaceRun(ticks: 10, policy: const SurfacePolicy(cooldownTicks: 40))
            ..send(0)
            ..send(25)
            ..send(40);
      expect(
        run.answers.map(
          (({int tick, SurfaceOutcome outcome}) each) => each.outcome,
        ),
        <SurfaceOutcome>[
          SurfaceOutcome.started,
          SurfaceOutcome.cooldown,
          SurfaceOutcome.started,
        ],
      );
      expect(run.shownSince(25), isNull);
      expect(run.shownSince(41), 40);
    });
  });

  group('title that is chosen by itself', () {
    List<int> shown(String trigger, {int repeat = 0, int until = 100}) {
      final SurfaceTitleTrigger arming = SurfaceTitleTrigger();
      return <int>[
        for (int tick = 0; tick < until; tick += 10)
          if (arming.arm(
            'a',
            'base',
            tick: tick,
            trigger: trigger,
            repeatTicks: repeat,
          ))
            tick,
      ];
    }

    test('select shows when it is chosen, repeat again and again', () {
      expect(shown('select'), <int>[0]);
      expect(shown('repeat', repeat: 40), <int>[0, 40, 80]);
    });

    test('once stays away when it is chosen again', () {
      final SurfaceTitleTrigger arming = SurfaceTitleTrigger();
      expect(arming.arm('a', 'base', tick: 0, trigger: 'once'), isTrue);
      arming.forget();
      expect(arming.arm('a', 'other', tick: 10, trigger: 'once'), isFalse);
      expect(arming.arm('b', 'base', tick: 20), isTrue);
    });

    test('another look shows', () {
      final SurfaceTitleTrigger arming = SurfaceTitleTrigger();
      expect(arming.arm('a', 'base', tick: 0), isTrue);
      expect(arming.arm('a', 'hurt', tick: 10), isTrue);
    });
  });

  group('the line over the hotbar', () {
    List<String> line(List<SurfaceSegment<String>> segments) => <String>[
      for (final SurfaceSegment<String> segment in composeSurfaceLine(segments))
        segment.value,
    ];
    SurfaceSegment<String> text(
      String value, {
      List<String> slots = const <String>['center'],
      int priority = 40,
      int since = 0,
      int? letters,
    }) => SurfaceSegment<String>(
      value,
      letters: letters ?? value.length,
      slots: slots,
      priority: priority,
      since: since,
      owner: value,
    );

    test('slots are an order, not a place', () {
      expect(
        line(<SurfaceSegment<String>>[
          text('right', slots: <String>['right']),
          text('left', slots: <String>['left']),
          text('center'),
        ]),
        <String>['left', 'center', 'right'],
      );
    });

    test('the first free slot, else the last wish', () {
      expect(
        line(<SurfaceSegment<String>>[
          text('first', priority: 60),
          text('second', slots: <String>['center', 'left']),
          text('third', slots: <String>['center', 'left'], priority: 30),
        ]),
        <String>['second', 'third', 'first'],
      );
    });

    test('older goes before newer at the same priority', () {
      expect(
        line(<SurfaceSegment<String>>[
          text('young', since: 9),
          text('old', since: 1),
        ]),
        <String>['old', 'young'],
      );
    });

    test('one that is too long for the line stays away', () {
      expect(
        line(<SurfaceSegment<String>>[
          text('long', letters: 100, priority: 60),
          text('longer', letters: 60),
          text('short', letters: 10, priority: 10),
          text('empty', letters: 0),
        ]),
        <String>['long', 'short'],
      );
    });
  });
}
