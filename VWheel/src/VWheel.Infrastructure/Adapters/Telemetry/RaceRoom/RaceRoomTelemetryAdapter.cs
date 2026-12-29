using System.Diagnostics;
using System.IO.MemoryMappedFiles;
using System.Runtime.InteropServices;
using VWheel.Application.Ports.Outbound;
using VWheel.Application.Services;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;

namespace VWheel.Infrastructure.Adapters.Telemetry.RaceRoom;

public sealed class RaceRoomTelemetryAdapter : ITelemetryProviderPort
{
    private const float RpsToRpmFactor = 60f / (2f * MathF.PI);
    private const float GravityMps2 = 9.80665f;
    private const int MtrlGrass = 2;
    private const int MtrlDirt = 3;
    private const int MtrlGravel = 4;
    private const int MtrlRumble = 5;
    private const int MtrlConcrete = 6;
    private readonly R3EPoller _poller = new();

    public string Name => _poller.Name;

    public void Start(Action<TelemetryFrame> onFrameReceived) => _poller.Start(onFrameReceived);

    public void Stop() => _poller.Stop();

    public void Dispose() => _poller.Dispose();

    internal static TelemetryFrame MapSharedData(in R3E.Data.Shared raw)
    {
        ushort rpm = ClampUShort(raw.EngineRps * RpsToRpmFactor);
        ushort maxRpm = ClampUShort(raw.MaxEngineRps * RpsToRpmFactor);
        ushort upshiftRpm = ClampUShort(raw.UpshiftRps * RpsToRpmFactor);
        float speedKmh = MathF.Max(0f, raw.CarSpeed * 3.6f);
        sbyte gear = raw.Gear == -2 ? (sbyte)0 : (sbyte)Math.Clamp(raw.Gear, -1, 12);

        byte fuelPercent = 0;
        if (raw.FuelCapacity > 0f && !float.IsNaN(raw.FuelLeft))
        {
            fuelPercent = ClampByte((raw.FuelLeft / raw.FuelCapacity) * 100f);
        }

        TelemetryStatusFlags flags = TelemetryStatusFlags.None;
        if (raw.PitLimiter == 1) flags |= TelemetryStatusFlags.PitLimiter;
        if (raw.AidSettings.Abs == 5) flags |= TelemetryStatusFlags.AbsActive;
        if (raw.AidSettings.Tc == 5) flags |= TelemetryStatusFlags.TcActive;
        if (raw.Drs.Available == 1) flags |= TelemetryStatusFlags.DrsAvailable;
        if (raw.Drs.Engaged == 1) flags |= TelemetryStatusFlags.DrsActive;
        if (raw.Flags.Yellow == 1) flags |= TelemetryStatusFlags.FlagYellow;
        if (raw.Flags.Blue == 1) flags |= TelemetryStatusFlags.FlagBlue;
        if (raw.Flags.Green == 1) flags |= TelemetryStatusFlags.FlagGreen;
        if (raw.Flags.Checkered == 1) flags |= TelemetryStatusFlags.FlagCheckered;
        if (raw.Flags.Black == 1) flags |= TelemetryStatusFlags.FlagBlack;
        if (raw.GameInMenus == 1 || raw.GamePaused == 1) flags |= TelemetryStatusFlags.InMenusOrPaused;

        int lapDeltaMs = 0;
        if (raw.TimeDeltaBestSelf > -999f && !float.IsNaN(raw.TimeDeltaBestSelf) && !float.IsInfinity(raw.TimeDeltaBestSelf))
        {
            lapDeltaMs = (int)MathF.Round(raw.TimeDeltaBestSelf * 1000f);
        }

        float svFL = SignedFinite(raw.Player.SuspensionVelocity.FrontLeft);
        float svFR = SignedFinite(raw.Player.SuspensionVelocity.FrontRight);
        float svRL = SignedFinite(raw.Player.SuspensionVelocity.RearLeft);
        float svRR = SignedFinite(raw.Player.SuspensionVelocity.RearRight);

        float maxSuspVel = MathF.Max(
            MathF.Max(MathF.Abs(svFL), MathF.Abs(svFR)),
            MathF.Max(MathF.Abs(svRL), MathF.Abs(svRR)));
        float suspAsymmetry = MathF.Max(
            MathF.Abs(svFL - svFR),
            MathF.Abs(svRL - svRR));

        byte kerbWheels = 0;
        byte offTrackWheels = 0;
        ClassifySurface(raw.TireOnMtrl.FrontLeft, MathF.Abs(svFL), ref kerbWheels, ref offTrackWheels);
        ClassifySurface(raw.TireOnMtrl.FrontRight, MathF.Abs(svFR), ref kerbWheels, ref offTrackWheels);
        ClassifySurface(raw.TireOnMtrl.RearLeft, MathF.Abs(svRL), ref kerbWheels, ref offTrackWheels);
        ClassifySurface(raw.TireOnMtrl.RearRight, MathF.Abs(svRR), ref kerbWheels, ref offTrackWheels);

        float latG = SanitizeFinite((float)raw.Player.LocalGforce.X);
        float vertG = SanitizeFinite((float)raw.Player.LocalGforce.Y);
        float lonG = SanitizeFinite((float)raw.Player.LocalGforce.Z);
        if (latG == 0f && vertG == 0f && lonG == 0f)
        {
            latG = SanitizeFinite(raw.LocalAcceleration.X / GravityMps2);
            vertG = SanitizeFinite(raw.LocalAcceleration.Y / GravityMps2);
            lonG = SanitizeFinite(raw.LocalAcceleration.Z / GravityMps2);
        }

        float carDamageTotal = ComputeDamageTotal(in raw.CarDamage);

        return new TelemetryFrame(
            Rpm: rpm,
            MaxRpm: maxRpm,
            UpshiftRpm: upshiftRpm,
            SpeedKmh: speedKmh,
            Gear: gear,
            FuelPercent: fuelPercent,
            StatusFlags: (ushort)flags,
            LapDeltaMs: lapDeltaMs,
            TireTempFL: ClampByte(raw.TireTemp.FrontLeft.CurrentTemp.Center),
            TireTempFR: ClampByte(raw.TireTemp.FrontRight.CurrentTemp.Center),
            TireTempRL: ClampByte(raw.TireTemp.RearLeft.CurrentTemp.Center),
            TireTempRR: ClampByte(raw.TireTemp.RearRight.CurrentTemp.Center),
            TireWearFL: ClampByte(raw.TireWear.FrontLeft * 100f),
            TireWearFR: ClampByte(raw.TireWear.FrontRight * 100f),
            TireWearRL: ClampByte(raw.TireWear.RearLeft * 100f),
            TireWearRR: ClampByte(raw.TireWear.RearRight * 100f),
            KerbWheelCount: kerbWheels,
            OffTrackWheelCount: offTrackWheels,
            MaxSuspensionVelocity: maxSuspVel,
            LateralG: latG,
            LongitudinalG: lonG,
            VerticalG: vertG,
            CarDamageTotal: carDamageTotal,
            SuspensionAsymmetry: suspAsymmetry);
    }

    private static void ClassifySurface(int material, float wheelSuspVelAbs, ref byte kerbWheels, ref byte offTrackWheels)
    {
        if (material == MtrlRumble || (material == MtrlConcrete && wheelSuspVelAbs >= 0.14f))
        {
            kerbWheels++;
        }
        else if (material is MtrlGrass or MtrlDirt or MtrlGravel)
        {
            offTrackWheels++;
        }
    }

    private static float SignedFinite(double value) => double.IsFinite(value) ? (float)value : 0f;

    private static float SanitizeFinite(float value) => float.IsFinite(value) ? value : 0f;

    private static float ComputeDamageTotal(in R3E.Data.CarDamage damage)
    {
        float sum = 0f;
        bool hasValid = false;
        AccumulateDamage(damage.Engine, ref sum, ref hasValid);
        AccumulateDamage(damage.Transmission, ref sum, ref hasValid);
        AccumulateDamage(damage.Aerodynamics, ref sum, ref hasValid);
        AccumulateDamage(damage.Suspension, ref sum, ref hasValid);
        return hasValid ? sum : -1f;
    }

    private static void AccumulateDamage(float value, ref float sum, ref bool hasValid)
    {
        if (float.IsFinite(value) && value >= 0f)
        {
            sum += value;
            hasValid = true;
        }
    }

    private static ushort ClampUShort(float value)
    {
        if (float.IsNaN(value) || float.IsInfinity(value) || value <= 0f)
        {
            return 0;
        }

        return (ushort)Math.Clamp(MathF.Round(value), 0f, ushort.MaxValue);
    }

    private static byte ClampByte(float value)
    {
        if (float.IsNaN(value) || float.IsInfinity(value) || value <= 0f)
        {
            return 0;
        }

        return (byte)Math.Clamp(MathF.Round(value), 0f, byte.MaxValue);
    }

    private sealed class R3EPoller : TelemetryProviderBase<R3E.Data.Shared>
    {
        private static readonly TimeSpan DisconnectedProcessCheckInterval = TimeSpan.FromMilliseconds(1000);
        private static readonly TimeSpan ConnectedProcessCheckInterval = TimeSpan.FromMilliseconds(2000);

        private MemoryMappedFile? _mappedFile;
        private MemoryMappedViewAccessor? _accessor;
        private byte[]? _buffer;
        private int _structSize;
        private long _lastProcessCheckTimestamp;
        private bool _lastProcessRunning;

        public R3EPoller()
            : base(TimeSpan.FromMilliseconds(16))
        {
        }

        public override string Name => "RaceRoom";

        protected override bool TryConnect()
        {
            if (!IsRaceRoomRunningCached(DisconnectedProcessCheckInterval))
            {
                return false;
            }

            try
            {
                _structSize = Marshal.SizeOf<R3E.Data.Shared>();
                _mappedFile = MemoryMappedFile.OpenExisting(
                    R3E.Constant.SharedMemoryName,
                    MemoryMappedFileRights.Read);
                _accessor = _mappedFile.CreateViewAccessor(0, _structSize, MemoryMappedFileAccess.Read);
                _buffer = new byte[_structSize];
                return true;
            }
            catch (FileNotFoundException)
            {
                CleanupMapping();
                return false;
            }
            catch
            {
                CleanupMapping();
                return false;
            }
        }

        protected override bool TryReadRaw(out R3E.Data.Shared raw)
        {
            raw = default;
            if (_accessor == null || _buffer == null || !IsRaceRoomRunningCached(ConnectedProcessCheckInterval))
            {
                return false;
            }

            try
            {
                _accessor.ReadArray(0, _buffer, 0, _structSize);
                GCHandle handle = GCHandle.Alloc(_buffer, GCHandleType.Pinned);
                try
                {
                    raw = Marshal.PtrToStructure<R3E.Data.Shared>(handle.AddrOfPinnedObject());
                }
                finally
                {
                    handle.Free();
                }

                return true;
            }
            catch
            {
                return false;
            }
        }

        protected override TelemetryFrame MapToFrame(in R3E.Data.Shared raw) => MapSharedData(in raw);

        protected override void OnDisconnected()
        {
            CleanupMapping();
            _lastProcessRunning = false;
        }

        private void CleanupMapping()
        {
            _accessor?.Dispose();
            _accessor = null;
            _mappedFile?.Dispose();
            _mappedFile = null;
            _buffer = null;
        }

        private bool IsRaceRoomRunningCached(TimeSpan minInterval)
        {
            long nowTs = Stopwatch.GetTimestamp();
            if (_lastProcessCheckTimestamp != 0)
            {
                double elapsedMs = (nowTs - _lastProcessCheckTimestamp) * 1000.0 / Stopwatch.Frequency;
                if (elapsedMs < minInterval.TotalMilliseconds)
                {
                    return _lastProcessRunning;
                }
            }

            _lastProcessCheckTimestamp = nowTs;
            _lastProcessRunning = CheckProcessExists("RRRE64") || CheckProcessExists("RRRE");
            return _lastProcessRunning;
        }

        private static bool CheckProcessExists(string processName)
        {
            Process[] processes = Process.GetProcessesByName(processName);
            bool found = processes.Length > 0;
            foreach (Process process in processes)
            {
                process.Dispose();
            }

            return found;
        }
    }
}
