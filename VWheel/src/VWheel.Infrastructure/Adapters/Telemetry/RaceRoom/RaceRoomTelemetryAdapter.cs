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
            TireWearRR: ClampByte(raw.TireWear.RearRight * 100f));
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
