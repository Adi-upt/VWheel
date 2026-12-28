using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using VWheel.Infrastructure.Adapters.Telemetry.RaceRoom;
using VWheel.Infrastructure.Adapters.Telemetry.SimHub;
using Xunit;
using R3E = VWheel.Infrastructure.Adapters.Telemetry.RaceRoom.R3E;

namespace VWheel.Tests.Infrastructure;

public class TelemetryMappingTests
{
    [Fact]
    public void RaceRoomMapSharedData_ConvertsRpsSpeedGearAndFlags()
    {
        var raw = new R3E.Data.Shared
        {
            EngineRps = 628.31854f,    // 100 rev/s = 6000 RPM
            MaxEngineRps = 837.75806f, // 8000 RPM
            UpshiftRps = 785.39819f,   // 7500 RPM
            CarSpeed = 50f,            // 180 km/h
            Gear = 4,
            FuelLeft = 30f,
            FuelCapacity = 60f,
            PitLimiter = 1,
            TimeDeltaBestSelf = -0.25f,
            AidSettings = new R3E.Data.AidSettings { Abs = 5, Tc = 1 },
            Flags = new R3E.Data.Flags { Yellow = 1 },
            Drs = new R3E.Data.DRS { Available = 1, Engaged = 1 },
            TireOnMtrl = new R3E.Data.TireData<int>
            {
                FrontLeft = 5,  // Rumble (kerb)
                FrontRight = 6, // Concrete with |SuspVel| >= 0.14 -> counted as kerb
                RearLeft = 4,   // Gravel (off-track)
                RearRight = 5   // Rumble (kerb)
            },
            Player = new R3E.Data.PlayerData
            {
                SuspensionVelocity = new R3E.Data.TireData<double>
                {
                    FrontLeft = -0.75,
                    FrontRight = 0.2,
                    RearLeft = 0.4,
                    RearRight = 0.1
                },
                LocalGforce = new R3E.Data.Vector3<double> { X = 1.8, Y = 0.4, Z = -2.2 }
            },
            CarDamage = new R3E.Data.CarDamage
            {
                Engine = 1.0f,
                Transmission = 0.9f,
                Aerodynamics = 0.8f,
                Suspension = 0.95f
            }
        };

        TelemetryFrame frame = RaceRoomTelemetryAdapter.MapSharedData(in raw);

        Assert.InRange(frame.Rpm, 5999, 6001);
        Assert.InRange(frame.MaxRpm, 7999, 8001);
        Assert.InRange(frame.UpshiftRpm, 7499, 7501);
        Assert.Equal(180f, frame.SpeedKmh, precision: 2);
        Assert.Equal((sbyte)4, frame.Gear);
        Assert.Equal((byte)50, frame.FuelPercent);
        Assert.Equal(-250, frame.LapDeltaMs);
        Assert.Equal((byte)3, frame.KerbWheelCount);
        Assert.Equal((byte)1, frame.OffTrackWheelCount);
        Assert.Equal(0.75f, frame.MaxSuspensionVelocity, precision: 3);
        Assert.Equal(0.95f, frame.SuspensionAsymmetry, precision: 3);
        Assert.Equal(1.8f, frame.LateralG, precision: 3);
        Assert.Equal(0.4f, frame.VerticalG, precision: 3);
        Assert.Equal(-2.2f, frame.LongitudinalG, precision: 3);
        Assert.Equal(3.65f, frame.CarDamageTotal, precision: 3);

        var flags = (TelemetryStatusFlags)frame.StatusFlags;
        Assert.True(flags.HasFlag(TelemetryStatusFlags.PitLimiter));
        Assert.True(flags.HasFlag(TelemetryStatusFlags.AbsActive));
        Assert.False(flags.HasFlag(TelemetryStatusFlags.TcActive));
        Assert.True(flags.HasFlag(TelemetryStatusFlags.FlagYellow));
        Assert.True(flags.HasFlag(TelemetryStatusFlags.DrsAvailable));
        Assert.True(flags.HasFlag(TelemetryStatusFlags.DrsActive));
    }

    [Fact]
    public void SimHubTryParseMessage_ParsesGearRpmMaxRpmAndOptionalSpeed()
    {
        Assert.True(SimHubUdpTelemetryAdapter.TryParseMessage("R;3200;7500;45.5", out TelemetryFrame reverse));
        Assert.Equal((sbyte)-1, reverse.Gear);
        Assert.Equal((ushort)3200, reverse.Rpm);
        Assert.Equal((ushort)7500, reverse.MaxRpm);
        Assert.Equal(45.5f, reverse.SpeedKmh, precision: 2);

        Assert.True(SimHubUdpTelemetryAdapter.TryParseMessage("N;900;8000", out TelemetryFrame neutral));
        Assert.Equal((sbyte)0, neutral.Gear);
        Assert.Equal((ushort)900, neutral.Rpm);

        Assert.False(SimHubUdpTelemetryAdapter.TryParseMessage("bad;data", out _));
    }
}
