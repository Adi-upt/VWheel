import 'dart:math';

enum LaunchPhase { idle, armed, biteHold, releasing }

sealed class LaunchClutchState {
  const LaunchClutchState();

  LaunchPhase get phase;

  double computeClutchPercent({
    required int nowMs,
    required double bitePoint,
    required int holdMs,
    required int releaseMs,
  });

  LaunchClutchState onTriggerDown(int nowMs);

  LaunchClutchState onTriggerUp(int nowMs);

  LaunchClutchState onTick({
    required int nowMs,
    required int holdMs,
    required int releaseMs,
  });
}

final class IdleLaunchState extends LaunchClutchState {
  const IdleLaunchState();

  @override
  LaunchPhase get phase => LaunchPhase.idle;

  @override
  double computeClutchPercent({
    required int nowMs,
    required double bitePoint,
    required int holdMs,
    required int releaseMs,
  }) =>
      0.0;

  @override
  LaunchClutchState onTriggerDown(int nowMs) => const ArmedLaunchState();

  @override
  LaunchClutchState onTriggerUp(int nowMs) => this;

  @override
  LaunchClutchState onTick({
    required int nowMs,
    required int holdMs,
    required int releaseMs,
  }) =>
      this;
}

final class ArmedLaunchState extends LaunchClutchState {
  const ArmedLaunchState();

  @override
  LaunchPhase get phase => LaunchPhase.armed;

  @override
  double computeClutchPercent({
    required int nowMs,
    required double bitePoint,
    required int holdMs,
    required int releaseMs,
  }) =>
      1.0;

  @override
  LaunchClutchState onTriggerDown(int nowMs) => this;

  @override
  LaunchClutchState onTriggerUp(int nowMs) =>
      BiteHoldLaunchState(startedAtMs: nowMs);

  @override
  LaunchClutchState onTick({
    required int nowMs,
    required int holdMs,
    required int releaseMs,
  }) =>
      this;
}

final class BiteHoldLaunchState extends LaunchClutchState {
  const BiteHoldLaunchState({required this.startedAtMs});

  final int startedAtMs;

  @override
  LaunchPhase get phase => LaunchPhase.biteHold;

  @override
  double computeClutchPercent({
    required int nowMs,
    required double bitePoint,
    required int holdMs,
    required int releaseMs,
  }) =>
      bitePoint.clamp(0.0, 1.0);

  @override
  LaunchClutchState onTriggerDown(int nowMs) => const ArmedLaunchState();

  @override
  LaunchClutchState onTriggerUp(int nowMs) => this;

  @override
  LaunchClutchState onTick({
    required int nowMs,
    required int holdMs,
    required int releaseMs,
  }) {
    if (nowMs - startedAtMs >= holdMs) {
      return ReleasingLaunchState(startedAtMs: nowMs);
    }
    return this;
  }
}

final class ReleasingLaunchState extends LaunchClutchState {
  const ReleasingLaunchState({required this.startedAtMs});

  final int startedAtMs;

  @override
  LaunchPhase get phase => LaunchPhase.releasing;

  @override
  double computeClutchPercent({
    required int nowMs,
    required double bitePoint,
    required int holdMs,
    required int releaseMs,
  }) {
    final progress = ((nowMs - startedAtMs) / max(1, releaseMs)).clamp(0.0, 1.0);
    return (bitePoint * (1.0 - progress)).clamp(0.0, 1.0);
  }

  @override
  LaunchClutchState onTriggerDown(int nowMs) => const ArmedLaunchState();

  @override
  LaunchClutchState onTriggerUp(int nowMs) => this;

  @override
  LaunchClutchState onTick({
    required int nowMs,
    required int holdMs,
    required int releaseMs,
  }) {
    if (nowMs - startedAtMs >= releaseMs) {
      return const IdleLaunchState();
    }
    return this;
  }
}
