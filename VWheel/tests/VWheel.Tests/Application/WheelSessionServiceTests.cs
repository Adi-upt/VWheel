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
        var configRepo = new FakeConfigRepository();
        var localization = new FakeLocalization();

        using var service = new WheelSessionService(
            controller,
            transport,
            beacon,
            configRepo,
            localization,
            new LinearSteeringStrategy(),
            () => now);

        Assert.True(service.Start(out string? errorKey));
        Assert.Null(errorKey);
        Assert.True(beacon.Started);
        Assert.Equal(SessionStatus.WaitingForClient, service.GetSnapshot().Status);

        byte[] packet = BuildInputPacket(90f, 16000, 0, 0, 0b101U);
        transport.EmitPacket(packet, "192.168.1.50:54321");

        Assert.Equal(1, controller.AcquireCalls);
        Assert.Equal(1, controller.ApplyCalls);
        Assert.Equal(SessionStatus.Connected, service.GetSnapshot().Status);
        Assert.Equal(90f, service.GetSnapshot().Input.SteeringAngle);

        now = now.AddSeconds(3);
        service.CheckTimeout();

        Assert.Equal(1, controller.RelinquishCalls);
        Assert.Equal(SessionStatus.Disconnected, service.GetSnapshot().Status);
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

    private static byte[] BuildInputPacket(float angle, ushort throttle, ushort brake, ushort clutch, uint buttons)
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

        public event Action<HapticSignal>? FfbReceived;

        public bool IsDriverEnabled() => true;
        public bool IsFfbSupported(uint deviceId) => true;
        public int GetButtonCount(uint deviceId) => 32;

        public bool Acquire(uint deviceId)
        {
            AcquireCalls++;
            return true;
        }

        public void Relinquish(uint deviceId) => RelinquishCalls++;

        public void ApplyInput(uint deviceId, int steeringAxisValue, WheelInputState state) => ApplyCalls++;

        public void RaiseFfb(HapticSignal signal) => FfbReceived?.Invoke(signal);

        public void Dispose()
        {
        }
    }

    private sealed class FakeTransport : ITransportPort
    {
        private Action<ReadOnlyMemory<byte>, string>? _handler;
        public List<byte[]> SentPayloads { get; } = [];

        public void Start(Action<ReadOnlyMemory<byte>, string> onDatagramReceived) => _handler = onDatagramReceived;
        public void Stop() => _handler = null;
        public void SendToActiveClient(ReadOnlyMemory<byte> payload) => SentPayloads.Add(payload.ToArray());
        public void EmitPacket(byte[] payload, string ep) => _handler?.Invoke(payload, ep);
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
