using VWheel.Domain.Enums;
using VWheel.Domain.Models;

namespace VWheel.Domain.Strategies;

public sealed class SimRacingTelemetryHapticsStrategy : ITelemetryHapticsStrategy
{
    private const int InitialWarmupFrames = 4;
    private const long ImpactCooldownMs = 180;
    private const long KerbCooldownMs = 50;
    private const long ShiftCooldownMs = 120;
    private const long AbsCooldownMs = 65;
    private const long TcCooldownMs = 70;
    private const long LimiterCooldownMs = 80;

    private bool _hasPrev;
    private int _warmupRemaining = InitialWarmupFrames;
    private sbyte _prevGear;
    private float _prevLatG;
    private float _prevLonG;
    private float _prevVertG;
    private float _prevDamageTotal = -1f;

    private long _lastImpactMs = long.MinValue / 2;
    private long _lastKerbMs = long.MinValue / 2;
    private long _lastShiftMs = long.MinValue / 2;
    private long _lastAbsMs = long.MinValue / 2;
    private long _lastTcMs = long.MinValue / 2;
    private long _lastLimiterMs = long.MinValue / 2;

    public HapticSignal? Evaluate(in TelemetryFrame frame, long nowMs)
    {
        var flags = (TelemetryStatusFlags)frame.StatusFlags;
        if ((flags & TelemetryStatusFlags.InMenusOrPaused) != 0)
        {
            Reset();
            return null;
        }

        float latG = SanitizeFinite(frame.LateralG);
        float lonG = SanitizeFinite(frame.LongitudinalG);
        float vertG = SanitizeFinite(frame.VerticalG);
        float maxSuspVel = MathF.Max(0f, SanitizeFinite(frame.MaxSuspensionVelocity));
        float suspAsym = MathF.Max(0f, SanitizeFinite(frame.SuspensionAsymmetry));
        float damage = float.IsFinite(frame.CarDamageTotal) ? frame.CarDamageTotal : -1f;

        if (!_hasPrev || _warmupRemaining > 0)
        {
            StoreBaseline(frame.Gear, latG, lonG, vertG, damage);
            _hasPrev = true;
            if (_warmupRemaining > 0)
            {
                _warmupRemaining--;
            }

            return null;
        }

        // Car repair / pit reset: damage recovered significantly -> do not emit fake crash.
        if (_prevDamageTotal >= 0f && damage >= 0f && (damage - _prevDamageTotal) > 0.05f)
        {
            StoreBaseline(frame.Gear, latG, lonG, vertG, damage);
            return null;
        }

        sbyte prevGear = _prevGear;
        float damageDrop = (_prevDamageTotal >= 0f && damage >= 0f)
            ? MathF.Max(0f, _prevDamageTotal - damage)
            : 0f;

        float dLat = latG - _prevLatG;
        float dLon = lonG - _prevLonG;
        float dVert = vertG - _prevVertG;
        float deltaG = MathF.Sqrt(dLat * dLat + dLon * dLon + dVert * dVert);
        float totalG = MathF.Sqrt(latG * latG + lonG * lonG + vertG * vertG);

        StoreBaseline(frame.Gear, latG, lonG, vertG, damage);

        // 1. Impact / wall collision (highest priority)
        if ((damageDrop > 0.015f || (deltaG >= 3.2f && totalG >= 3.2f) || (totalG >= 6.5f && frame.SpeedKmh > 15f)) &&
            nowMs - _lastImpactMs >= ImpactCooldownMs)
        {
            float score = MathF.Max(damageDrop * 450f, MathF.Max(deltaG * 32f, totalG * 22f));
            byte intensity = (byte)Math.Clamp(MathF.Round(150f + score), 175f, 255f);
            ushort duration = (ushort)Math.Clamp(MathF.Round(90f + (intensity - 175f) * 0.75f), 90f, 150f);
            _lastImpactMs = nowMs;
            return new HapticSignal(HapticSource.Impact, intensity, duration);
        }

        // 2. Kerb / off-track / sharp bump
        if (frame.SpeedKmh >= 12f && nowMs - _lastKerbMs >= KerbCooldownMs)
        {
            if (frame.KerbWheelCount > 0)
            {
                float speedFactor = Math.Clamp((frame.SpeedKmh - 10f) / 110f, 0.25f, 1.0f);
                float suspFactor = Math.Clamp(maxSuspVel / 0.8f, 0.0f, 1.0f);
                float wheelFactor = 0.55f + 0.15f * Math.Min((int)frame.KerbWheelCount, 3);
                byte intensity = (byte)Math.Clamp(
                    MathF.Round((85f + 95f * speedFactor + 65f * suspFactor) * wheelFactor),
                    85f,
                    235f);
                _lastKerbMs = nowMs;
                return new HapticSignal(HapticSource.Kerb, intensity, 34);
            }

            if (frame.OffTrackWheelCount > 0)
            {
                float speedFactor = Math.Clamp((frame.SpeedKmh - 10f) / 90f, 0.25f, 1.0f);
                float wheelFactor = 0.55f + 0.15f * Math.Min((int)frame.OffTrackWheelCount, 3);
                byte intensity = (byte)Math.Clamp(
                    MathF.Round((80f + 115f * speedFactor) * wheelFactor),
                    75f,
                    200f);
                _lastKerbMs = nowMs;
                return new HapticSignal(HapticSource.Kerb, intensity, 42);
            }

            if (suspAsym >= 0.18f && maxSuspVel >= 0.20f && frame.SpeedKmh >= 18f)
            {
                float intensityVal = 90f + (suspAsym - 0.18f) * 180f + (maxSuspVel - 0.20f) * 90f;
                byte intensity = (byte)Math.Clamp(MathF.Round(intensityVal), 95f, 225f);
                _lastKerbMs = nowMs;
                return new HapticSignal(HapticSource.Kerb, intensity, 30);
            }

            if (maxSuspVel >= 0.40f && frame.SpeedKmh >= 20f)
            {
                byte intensity = (byte)Math.Clamp(
                    MathF.Round(90f + (maxSuspVel - 0.40f) * 110f),
                    90f,
                    220f);
                _lastKerbMs = nowMs;
                return new HapticSignal(HapticSource.Kerb, intensity, 28);
            }
        }

        // 3. Gear shift edge
        if (frame.Gear != prevGear &&
            frame.Gear != 0 &&
            prevGear != 0 &&
            frame.Rpm > 500 &&
            nowMs - _lastShiftMs >= ShiftCooldownMs)
        {
            byte intensity = frame.Gear > prevGear ? (byte)165 : (byte)185;
            _lastShiftMs = nowMs;
            return new HapticSignal(HapticSource.GearShift, intensity, 22);
        }

        // 4. ABS pulsing
        if ((flags & TelemetryStatusFlags.AbsActive) != 0 &&
            frame.SpeedKmh > 15f &&
            nowMs - _lastAbsMs >= AbsCooldownMs)
        {
            _lastAbsMs = nowMs;
            return new HapticSignal(HapticSource.Abs, 145, 22);
        }

        // 5. Traction control intervention
        if ((flags & TelemetryStatusFlags.TcActive) != 0 &&
            frame.SpeedKmh > 15f &&
            nowMs - _lastTcMs >= TcCooldownMs)
        {
            _lastTcMs = nowMs;
            return new HapticSignal(HapticSource.TractionControl, 115, 18);
        }

        // 6. Rev limiter bounce
        if (frame.MaxRpm > 0 &&
            frame.Gear > 0 &&
            frame.Rpm >= frame.MaxRpm * 0.985f &&
            nowMs - _lastLimiterMs >= LimiterCooldownMs)
        {
            _lastLimiterMs = nowMs;
            return new HapticSignal(HapticSource.RevLimiter, 120, 20);
        }

        return null;
    }

    public void Reset()
    {
        _hasPrev = false;
        _warmupRemaining = InitialWarmupFrames;
        _prevGear = 0;
        _prevLatG = 0f;
        _prevLonG = 0f;
        _prevVertG = 0f;
        _prevDamageTotal = -1f;
    }

    private void StoreBaseline(sbyte gear, float latG, float lonG, float vertG, float damage)
    {
        _prevGear = gear;
        _prevLatG = latG;
        _prevLonG = lonG;
        _prevVertG = vertG;
        _prevDamageTotal = damage;
    }

    private static float SanitizeFinite(float value) => float.IsFinite(value) ? value : 0f;
}
