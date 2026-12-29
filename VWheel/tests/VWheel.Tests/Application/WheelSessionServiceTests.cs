using System.Buffers.Binary;
using VWheel.Application.Ports.Outbound;
using VWheel.Application.Protocol;
using VWheel.Application.Services;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using VWheel.Domain.Strategies;
using Xunit;

namespace VWheel.Tests.Application;

public class WheelSessionServiceTests
{
    [Fact]
    public void Start_AcquiresOnPacket_AndRelinquishesOnTimeout()
    {
        DateTime now = new(2026, 6, 1, 12, 0, 0, DateTimeKind.Utc);
        var controller = new FakeController();
        var transport = new FakeTransport();
        var beacon = new FakeBeacon();

        using var service = new WheelSessionService(
            controller,
            transport,
            beacon,
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy(),
            () => now);

        Assert.True(service.Start(out string? errorKey));
        Assert.Null(errorKey);
        Assert.True(beacon.Started);
        Assert.Equal(SessionStatus.WaitingForClient, service.GetSnapshot().Status);

        byte[] packet = BuildInputV1Packet(90f, 16000, 0, 0, 0b101U);
        transport.EmitPacket(packet, "192.168.1.50:54321", "UDP (Wi-Fi/LAN)");

        Assert.Equal(1, controller.AcquireCalls);
        Assert.Equal(1, controller.ApplyCalls);
        Assert.Equal(SessionStatus.Connected, service.GetSnapshot().Status);
        Assert.Equal(90f, service.GetSnapshot().Input.SteeringAngle);
        Assert.Equal("UDP (Wi-Fi/LAN)", service.GetSnapshot().TransportMode);

        now = now.AddSeconds(3);
        service.CheckTimeout();

        Assert.Equal(1, controller.RelinquishCalls);
        Assert.Equal(SessionStatus.Disconnected, service.GetSnapshot().Status);
    }

    [Fact]
    public void HeartbeatV2_EchoesBack_AndKeepsSessionAlivePastTimeout()
    {
        DateTime now = new(2026, 6, 1, 12, 0, 0, DateTimeKind.Utc);
        var controller = new FakeController();
        var transport = new FakeTransport();

        using var service = new WheelSessionService(
            controller,
            transport,
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy(),
            () => now);

        Assert.True(service.Start(out _));

        byte[] hb = new byte[VWheelPacketCodec.HeartbeatV2Size];
        VWheelPacketCodec.EncodeHeartbeatV2(777U, hb);

        transport.EmitPacket(hb, "127.0.0.1:50000", "TCP (USB ADB)");
        Assert.Equal(SessionStatus.Connected, service.GetSnapshot().Status);
        Assert.Single(transport.SentPayloads);
        Assert.True(VWheelPacketCodec.TryDecodeHeartbeatV2(transport.SentPayloads[0], out uint echoedTs));
        Assert.Equal(777U, echoedTs);

        now = now.AddSeconds(1.5);
        transport.EmitPacket(hb, "127.0.0.1:50000", "TCP (USB ADB)");
        now = now.AddSeconds(1.5);
        service.CheckTimeout();

        Assert.Equal(SessionStatus.Connected, service.GetSnapshot().Status);
        Assert.Equal(0, controller.RelinquishCalls);
    }

    [Fact]
    public void InputPackets_DoNotPollIsFfbSupportedPerPacket()
    {
        var controller = new FakeController();
        var transport = new FakeTransport();
        using var service = new WheelSessionService(
            controller,
            transport,
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy());

        Assert.True(service.Start(out _));
        int baselineFfbChecks = controller.IsFfbSupportedCalls;

        byte[] packet = new byte[VWheelPacketCodec.InputV2Size];
        for (uint i = 1; i <= 10; i++)
        {
            VWheelPacketCodec.EncodeInputV2(i, new WheelInputState(i, 0, 0, 0, 0, 0), packet);
            transport.EmitPacket(packet, "192.168.1.50:54321", "UDP (Wi-Fi/LAN)");
        }

        // At most 1 check when acquiring vJoy on the first packet, never on subsequent packets.
        Assert.InRange(controller.IsFfbSupportedCalls - baselineFfbChecks, 0, 1);
    }

    [Fact]
    public void TelemetryProvider_UpdatesSnapshotAndSendsV2Packet()
    {
        var transport = new FakeTransport();
        var raceRoom = new FakeTelemetryProvider("RaceRoom");
        var simHub = new FakeTelemetryProvider("SimHub");

        using var service = new WheelSessionService(
            new FakeController(),
            transport,
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy(),
            telemetryProviders: [raceRoom, simHub]);

        Assert.True(service.Start(out _));

        byte[] hb = new byte[VWheelPacketCodec.HeartbeatV2Size];
        VWheelPacketCodec.EncodeHeartbeatV2(1U, hb);
        transport.EmitPacket(hb, "192.168.1.21:54321", "UDP (Wi-Fi/LAN)");
        transport.SentPayloads.Clear();

        var rrFrame = new TelemetryFrame(6800, 8500, 8100, 192.5f, 3, 50, 0);
        raceRoom.Emit(rrFrame);
        simHub.Emit(new TelemetryFrame(1000, 8000, 7600, 20f, 1, 0, 0)); // Ignored while RaceRoom active.

        Assert.Equal("RaceRoom", service.GetSnapshot().ActiveTelemetrySource);
        Assert.Equal((ushort)6800, service.GetSnapshot().Telemetry.Rpm);
        Assert.Single(transport.SentPayloads);
        Assert.Equal(VWheelPacketCodec.TelemetryV2Size, transport.SentPayloads[0].Length);
        Assert.Equal(VWheelPacketCodec.MsgTypeTelemetry, transport.SentPayloads[0][2]);
    }

    [Fact]
    public void FfbBelowThreshold_IsFilteredOut_AboveThresholdIsSent()
    {
        var controller = new FakeController();
        var transport = new FakeTransport();
        using var service = new WheelSessionService(
            controller,
            transport,
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy());

        Assert.True(service.Start(out _));

        controller.RaiseFfb(new HapticSignal(HapticSource.DirectInputPeriodic, 10));
        Assert.Empty(transport.SentPayloads);

        controller.RaiseFfb(new HapticSignal(HapticSource.DirectInputConstant, 200));
        Assert.Single(transport.SentPayloads);
        Assert.Equal(new byte[] { 1, 200 }, transport.SentPayloads[0]);
        Assert.Equal(1, service.GetSnapshot().FfbPacketsSent);
        Assert.Equal((byte)200, service.GetSnapshot().LastFfbIntensity);
    }

    [Fact]
    public void Start_WhenTransportFails_ReturnsPortInUseErrorAndStaysStopped()
    {
        var transport = new FakeTransport { StartResult = false };
        var beacon = new FakeBeacon();
        using var service = new WheelSessionService(
            new FakeController(),
            transport,
            beacon,
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy());

        Assert.False(service.Start(out string? errorKey));
        Assert.Equal("port_in_use_err", errorKey);
        Assert.False(service.IsRunning);
        Assert.False(beacon.Started);
    }

    [Fact]
    public void StaleTelemetry_IsClearedAfterTimeout()
    {
        DateTime now = new(2026, 6, 1, 12, 0, 0, DateTimeKind.Utc);
        var raceRoom = new FakeTelemetryProvider("RaceRoom");
        using var service = new WheelSessionService(
            new FakeController(),
            new FakeTransport(),
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy(),
            () => now,
            telemetryProviders: [raceRoom]);

        Assert.True(service.Start(out _));
        raceRoom.Emit(new TelemetryFrame(5000, 8000, 7600, 140f, 3, 50, 0));
        Assert.Equal("RaceRoom", service.GetSnapshot().ActiveTelemetrySource);

        now = now.AddSeconds(4);
        service.CheckTimeout();

        Assert.Equal(string.Empty, service.GetSnapshot().ActiveTelemetrySource);
        Assert.Equal((ushort)0, service.GetSnapshot().Telemetry.Rpm);
    }

    [Fact]
    public void ToggleLanguage_UpdatesLocalizationAndPersistsConfig()
    {
        var configRepo = new FakeConfigRepository();
        var localization = new FakeLocalization();
        using var service = new WheelSessionService(
            new FakeController(),
            new FakeTransport(),
            new FakeBeacon(),
            configRepo,
            localization,
            new LinearSteeringStrategy());

        service.ToggleLanguage();

        Assert.Equal("es", localization.CurrentLanguage);
        Assert.Equal("es", configRepo.SavedConfig?.Language);
    }

    [Fact]
    public void TelemetryHaptics_EmitsKerbAndImpactV2Packets_AndImpactBypassesDirectInputThrottle()
    {
        DateTime now = new(2026, 6, 1, 12, 0, 0, DateTimeKind.Utc);
        var controller = new FakeController();
        var transport = new FakeTransport();
        var raceRoom = new FakeTelemetryProvider("RaceRoom");

        using var service = new WheelSessionService(
            controller,
            transport,
            new FakeBeacon(),
            new FakeConfigRepository(),
            new FakeLocalization(),
            new LinearSteeringStrategy(),
            () => now,
            telemetryProviders: [raceRoom]);

        Assert.True(service.Start(out _));

        // Connect as Protocol v2 client
        byte[] hb = new byte[VWheelPacketCodec.HeartbeatV2Size];
        VWheelPacketCodec.EncodeHeartbeatV2(1U, hb);
        transport.EmitPacket(hb, "192.168.1.21:54321", "UDP (Wi-Fi/LAN)");
        transport.SentPayloads.Clear();

        // Warmup frames (4)
        var baseFrame = new TelemetryFrame(5000, 8000, 7600, 120f, 3, 50, 0, CarDamageTotal: 4.0f);
        for (int i = 0; i < 4; i++)
        {
            raceRoom.Emit(baseFrame);
            now = now.AddMilliseconds(20);
        }

        transport.SentPayloads.Clear();

        // Trigger DirectInput FFB to prime 40ms throttle gate
        controller.RaiseFfb(new HapticSignal(HapticSource.DirectInputConstant, 90));
        Assert.Single(transport.SentPayloads);
        Assert.Equal((byte)HapticSource.DirectInputConstant, transport.SentPayloads[0][4]);

        // Immediate impact must bypass DirectInput throttle and emit MsgTypeHaptic with HapticSource.Impact
        var crashFrame = new TelemetryFrame(
            4800, 8000, 7600, 100f, 3, 50, 0,
            KerbWheelCount: 2,
            LateralG: 5.0f,
            CarDamageTotal: 3.7f);
        raceRoom.Emit(crashFrame);

        var hapticPackets = transport.SentPayloads
            .Where(p => p.Length == VWheelPacketCodec.HapticV2Size && p[2] == VWheelPacketCodec.MsgTypeHaptic)
            .ToList();

        Assert.Equal(2, hapticPackets.Count);
        Assert.Equal((byte)HapticSource.Impact, hapticPackets[1][4]);
        Assert.Equal(HapticSource.Impact, service.GetSnapshot().LastHapticSource);

        // Gradual recovery from crash G-load before hitting kerb
        now = now.AddMilliseconds(100);
        raceRoom.Emit(new TelemetryFrame(
            4900, 8000, 7600, 105f, 3, 50, 0,
            LateralG: 2.5f,
            CarDamageTotal: 3.7f));
        now = now.AddMilliseconds(100);
        raceRoom.Emit(new TelemetryFrame(
            5000, 8000, 7600, 110f, 3, 50, 0,
            LateralG: 0.5f,
            CarDamageTotal: 3.7f));

        // Advance past cooldown and hit kerb
        now = now.AddMilliseconds(200);
        transport.SentPayloads.Clear();
        var kerbFrame = new TelemetryFrame(
            5200, 8000, 7600, 120f, 3, 50, 0,
            KerbWheelCount: 2,
            MaxSuspensionVelocity: 0.4f,
            LateralG: 0.5f,
            CarDamageTotal: 3.7f);
        raceRoom.Emit(kerbFrame);

        var kerbPacket = transport.SentPayloads
            .Single(p => p.Length == VWheelPacketCodec.HapticV2Size && p[2] == VWheelPacketCodec.MsgTypeHaptic);
        Assert.Equal((byte)HapticSource.Kerb, kerbPacket[4]);
        Assert.Equal(HapticSource.Kerb, service.GetSnapshot().LastHapticSource);
    }

    [Fact]
    public void UpdateCalibration_PersistsConfig_AndActivatesGammaAndDeadzoneStrategy()
    {
        var controller = new FakeController();
        var transport = new FakeTransport();
        var configRepo = new FakeConfigRepository();
        using var service = new WheelSessionService(
            controller,
            transport,
            new FakeBeacon(),
            configRepo,
            new FakeLocalization(),
            new LinearSteeringStrategy());

        Assert.True(service.Start(out _));

        var cal = new AxisCalibration(MaxRotationDegrees: 900f, DeadzoneDegrees: 2f, Gamma: 1.5f);
        service.UpdateCalibration(cal);

        Assert.Equal(cal, service.GetCalibration());
        Assert.Equal(cal, configRepo.SavedConfig?.Calibration);

        byte[] packet = new byte[VWheelPacketCodec.InputV2Size];
        // Angle inside deadzone -> center 16384
        VWheelPacketCodec.EncodeInputV2(1U, new WheelInputState(1.5f, 0, 0, 0, 0, 0), packet);
        transport.EmitPacket(packet, "192.168.1.50:54321", "UDP (Wi-Fi/LAN)");
        Assert.Equal(16384, controller.LastSteeringAxisValue);

        // Angle at +450 deg (half of 900 lock) -> max axis 32767
        VWheelPacketCodec.EncodeInputV2(2U, new WheelInputState(450f, 0, 0, 0, 0, 0), packet);
        transport.EmitPacket(packet, "192.168.1.50:54321", "UDP (Wi-Fi/LAN)");
        Assert.Equal(32767, controller.LastSteeringAxisValue);
    }

    private static byte[] BuildInputV1Packet(float angle, ushort throttle, ushort brake, ushort clutch, uint buttons)
    {
        byte[] packet = new byte[VWheelPacketCodec.InputV1Size];
        BinaryPrimitives.WriteSingleLittleEndian(packet.AsSpan(0, 4), angle);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(4, 2), throttle);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(6, 2), brake);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(8, 2), clutch);
        BinaryPrimitives.WriteUInt32LittleEndian(packet.AsSpan(10, 4), buttons);
        return packet;
    }

    private sealed class FakeController : IVirtualControllerPort
    {
        public int AcquireCalls { get; private set; }
        public int RelinquishCalls { get; private set; }
        public int ApplyCalls { get; private set; }
        public int IsFfbSupportedCalls { get; private set; }
        public int LastSteeringAxisValue { get; private set; }

        public event Action<HapticSignal>? FfbReceived;

        public bool IsDriverEnabled() => true;

        public bool IsFfbSupported(uint deviceId)
        {
            IsFfbSupportedCalls++;
            return true;
        }

        public int GetButtonCount(uint deviceId) => 32;

        public bool Acquire(uint deviceId)
        {
            AcquireCalls++;
            return true;
        }

        public void Relinquish(uint deviceId) => RelinquishCalls++;

        public void ApplyInput(uint deviceId, int steeringAxisValue, WheelInputState state)
        {
            ApplyCalls++;
            LastSteeringAxisValue = steeringAxisValue;
        }

        public void RaiseFfb(HapticSignal signal) => FfbReceived?.Invoke(signal);

        public void Dispose()
        {
        }
    }

    private sealed class FakeTransport : ITransportPort
    {
        private Action<ReadOnlyMemory<byte>, string, string>? _handler;
        public bool StartResult { get; set; } = true;
        public List<byte[]> SentPayloads { get; } = [];

        public bool Start(Action<ReadOnlyMemory<byte>, string, string> onPacketReceived)
        {
            if (!StartResult) return false;
            _handler = onPacketReceived;
            return true;
        }

        public void Stop() => _handler = null;
        public void SendToActiveClient(ReadOnlyMemory<byte> payload) => SentPayloads.Add(payload.ToArray());
        public void EmitPacket(byte[] payload, string ep, string mode) => _handler?.Invoke(payload, ep, mode);
        public void Dispose()
        {
        }
    }

    private sealed class FakeBeacon : IBeaconPort
    {
        public bool Started { get; private set; }
        public void Start() => Started = true;
        public void Stop() => Started = false;
        public void Dispose()
        {
        }
    }

    private sealed class FakeTelemetryProvider : ITelemetryProviderPort
    {
        private Action<TelemetryFrame>? _handler;
        public FakeTelemetryProvider(string name) => Name = name;
        public string Name { get; }
        public void Start(Action<TelemetryFrame> onFrameReceived) => _handler = onFrameReceived;
        public void Stop() => _handler = null;
        public void Emit(TelemetryFrame frame) => _handler?.Invoke(frame);
        public void Dispose()
        {
        }
    }

    private sealed class FakeConfigRepository : IConfigRepositoryPort
    {
        public AppConfig? SavedConfig { get; private set; }
        public AppConfig Load() => SavedConfig ?? new AppConfig();
        public void Save(AppConfig config) => SavedConfig = config;
    }

    private sealed class FakeLocalization : ILocalizationPort
    {
        public string CurrentLanguage { get; private set; } = "en";
        public void SetLanguage(string languageCode) => CurrentLanguage = languageCode;
        public string Get(string key) => $"{CurrentLanguage}:{key}";
    }
}
