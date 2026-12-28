/// What happens when a surface is sent while another one still shows:
/// `SurfaceQueue.java` and `SurfaceDispatchPolicy.java`.
library;

enum SurfaceOutcome { started, queued, rejected, cooldown, duplicate }

/// The `delivery` of a document. What is missing or not allowed has the value
/// that Gloss starts with.
final class SurfacePolicy {
  const SurfacePolicy({
    this.mode = 'replace',
    this.preempt = 'always',
    this.maxPending = 32,
    this.overflow = 'reject',
    this.cooldownTicks = 0,
    this.deduplicate = 'none',
    this.expireTicks = 1200,
  });

  factory SurfacePolicy.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const SurfacePolicy();
    String word(String key, List<String> allowed) => switch (json[key]) {
      final String value when allowed.contains(value) => value,
      _ => allowed.first,
    };
    int number(String key, int fallback, int least, int most) =>
        switch (json[key]) {
          final num value when value >= least && value <= most => value.toInt(),
          _ => fallback,
        };
    return SurfacePolicy(
      mode: word('mode', const <String>['replace', 'queue', 'drop']),
      preempt: word('preempt', const <String>['always', 'higher', 'never']),
      maxPending: number('maxPending', 32, 1, 256),
      overflow: word('overflow', const <String>['reject', 'drop-oldest']),
      cooldownTicks: number('cooldownTicks', 0, 0, 72000),
      deduplicate: word('deduplicate', const <String>[
        'none',
        'purpose',
        'content',
      ]),
      expireTicks: number('expireTicks', 1200, 1, 72000),
    );
  }

  final String mode, preempt, overflow, deduplicate;
  final int maxPending, cooldownTicks, expireTicks;
}

final class SurfaceRequest<T> {
  const SurfaceRequest({
    required this.purpose,
    required this.content,
    required this.durationTicks,
    required this.value,
    this.priority = 0,
    this.policy = const SurfacePolicy(),
  });

  final String purpose, content;
  final int priority, durationTicks;
  final SurfacePolicy policy;
  final T value;
}

final class SurfaceActive<T> {
  SurfaceActive(this.request, this.startedAt)
    : endsAt = startedAt + request.durationTicks;

  final SurfaceRequest<T> request;
  final int startedAt, endsAt;
}

final class SurfaceQueue<T> {
  final List<({SurfaceRequest<T> request, int expiresAt})> _pending =
      <({SurfaceRequest<T> request, int expiresAt})>[];
  final Map<String, int> _cooldowns = <String, int>{};
  SurfaceActive<T>? _active;

  int get pendingCount => _pending.length;

  SurfaceOutcome offer(SurfaceRequest<T> request, int tick) {
    advance(tick);
    final SurfacePolicy policy = request.policy;
    final int? previous = _cooldowns[request.purpose];
    if (previous != null && tick - previous < policy.cooldownTicks) {
      return SurfaceOutcome.cooldown;
    }
    if (_duplicate(request)) return SurfaceOutcome.duplicate;
    if (_active == null || policy.mode != 'drop' && _preempts(request)) {
      _active = SurfaceActive<T>(request, tick);
      _cooldowns[request.purpose] = tick;
      return SurfaceOutcome.started;
    }
    if (policy.mode != 'queue') return SurfaceOutcome.rejected;
    if (_pending.length >= policy.maxPending) {
      if (policy.overflow == 'reject') return SurfaceOutcome.rejected;
      _pending.removeRange(0, _pending.length - policy.maxPending + 1);
    }
    _pending.add((request: request, expiresAt: tick + policy.expireTicks));
    _cooldowns[request.purpose] = tick;
    return SurfaceOutcome.queued;
  }

  /// What shows at [tick], which never goes back.
  SurfaceActive<T>? advance(int tick) {
    _pending.removeWhere(
      (({SurfaceRequest<T> request, int expiresAt}) entry) =>
          tick >= entry.expiresAt,
    );
    if (_active case final SurfaceActive<T> active when tick >= active.endsAt) {
      _active = null;
    }
    if (_active == null && _pending.isNotEmpty) {
      _active = SurfaceActive<T>(_pending.removeAt(0).request, tick);
    }
    return _active;
  }

  void clear() {
    _active = null;
    _pending.clear();
    _cooldowns.clear();
  }

  bool _preempts(SurfaceRequest<T> request) => switch (request.policy.preempt) {
    'always' => true,
    'higher' => request.priority > _active!.request.priority,
    _ => false,
  };

  bool _duplicate(SurfaceRequest<T> request) {
    final String mode = request.policy.deduplicate;
    if (mode == 'none') return false;
    bool same(SurfaceRequest<T> other) => mode == 'purpose'
        ? other.purpose == request.purpose
        : other.content == request.content;
    return _active != null && same(_active!.request) ||
        _pending.any(
          (({SurfaceRequest<T> request, int expiresAt}) entry) =>
              same(entry.request),
        );
  }
}

/// When a title that is chosen by itself shows again: `TitleTrigger.java`.
final class SurfaceTitleTrigger {
  final Set<String> _once = <String>{};
  String? _key;
  int _tick = 0;

  bool arm(
    String surface,
    String look, {
    required int tick,
    String trigger = 'select',
    int repeatTicks = 0,
  }) {
    final String key = '$surface/$look';
    final bool fires = trigger == 'once'
        ? _once.add(surface)
        : key != _key || trigger == 'repeat' && tick - _tick >= repeatTicks;
    if (!fires) return false;
    _key = key;
    _tick = tick;
    return true;
  }

  void forget() => _key = null;
}
