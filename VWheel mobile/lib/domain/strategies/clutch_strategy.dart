import 'dart:math';

import '../states/launch_clutch_state.dart';

abstract class ClutchStrategy {
  LaunchPhase get phase;

  bool get isSequenceActive;

  double get effectiveClutchPercent;

  double get bitePointPercent;

  int get releaseDurationMs;

  void configure({
    required double bitePointPercent,
    required int releaseDurationMs,
  });

  void setManualClutch(double percent);

  double onLaunchTriggerChanged({required bool pressed, required int nowMs});

  double tick(int nowMs);

  void reset();
}

class AutoBitePointClutchStrategy implements ClutchStrategy {
  double _bitePoint = 0.55;
  int _releaseMs = 700;
  double _manualClutch = 0.0;
  double _autoClutch = 0.0;
  LaunchClutchState _state = const IdleLaunchState();

  int get _holdMs => (_releaseMs * 0.25).round().clamp(120, 320);

  @override
  LaunchPhase get phase => _state.phase;

  @override
  bool get isSequenceActive =>
      _state.phase == LaunchPhase.biteHold ||
      _state.phase == LaunchPhase.releasing;

  @override
  double get effectiveClutchPercent =>
      max(_manualClutch, _autoClutch).clamp(0.0, 1.0);

  @override
  double get bitePointPercent => _bitePoint;

  @override
  int get releaseDurationMs => _releaseMs;

  @override
  void configure({
    required double bitePointPercent,
    required int releaseDurationMs,
  }) {
    _bitePoint = bitePointPercent.clamp(0.20, 0.85);
    _releaseMs = releaseDurationMs.clamp(200, 2000);
  }

  @override
  void setManualClutch(double percent) {
    _manualClutch = percent.clamp(0.0, 1.0);
  }

  @override
  double onLaunchTriggerChanged({required bool pressed, required int nowMs}) {
    _state = pressed ? _state.onTriggerDown(nowMs) : _state.onTriggerUp(nowMs);
    _autoClutch = _state.computeClutchPercent(
      nowMs: nowMs,
      bitePoint: _bitePoint,
      holdMs: _holdMs,
      releaseMs: _releaseMs,
    );
    return effectiveClutchPercent;
  }

  @override
  double tick(int nowMs) {
    _state = _state.onTick(
      nowMs: nowMs,
      holdMs: _holdMs,
      releaseMs: _releaseMs,
    );
    _autoClutch = _state.computeClutchPercent(
      nowMs: nowMs,
      bitePoint: _bitePoint,
      holdMs: _holdMs,
      releaseMs: _releaseMs,
    );
    return effectiveClutchPercent;
  }

  @override
  void reset() {
    _state = const IdleLaunchState();
    _manualClutch = 0.0;
    _autoClutch = 0.0;
  }
}
