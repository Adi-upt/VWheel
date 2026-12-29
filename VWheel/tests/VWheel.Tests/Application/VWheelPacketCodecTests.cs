using System.Buffers.Binary;
using VWheel.Application.Protocol;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using Xunit;

namespace VWheel.Tests.Application;

public class VWheelPacketCodecTests
{
    [Fact]
    public void TryDecodeInputV1_Valid14BytePacket_DecodesAllFields()
    {
        byte[] packet = new byte[VWheelPacketCodec.InputV1Size];
        BinaryPrimitives.WriteSingleLittleEndian(packet.AsSpan(0, 4), -45.5f);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(4, 2), 12000);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(6, 2), 5000);
        BinaryPrimitives.WriteUInt16LittleEndian(packet.AsSpan(8, 2), 3000);
        BinaryPrimitives.WriteUInt32LittleEndian(packet.AsSpan(10, 4), 0x8000_0005U);

        bool ok = VWheelPacketCodec.TryDecodeInputV1(packet, out WheelInputState state);

        Assert.True(ok);
        Assert.Equal(-45.5f, state.SteeringAngle);
        Assert.Equal((ushort)12000, state.Throttle);
        Assert.Equal((ushort)5000, state.Brake);
        Assert.Equal((ushort)3000, state.Clutch);
        Assert.Equal(0x8000_0005U, state.Buttons);
    }

    [Fact]
    public void TryDecodeInputV1_WrongLength_ReturnsFalse()
    {
        Assert.False(VWheelPacketCodec.TryDecodeInputV1(new byte[10], out _));
        Assert.False(VWheelPacketCodec.TryDecodeInputV1(new byte[24], out _));
    }

    [Fact]
    public void EncodeDecodeInputV2_RoundtripPreservesAllFields()
    {
        Span<byte> buffer = stackalloc byte[VWheelPacketCodec.InputV2Size];
        var original = new WheelInputState(67.25f, 32000, 1200, 400, 15000, 0x00F0_000AU);

        int written = VWheelPacketCodec.EncodeInputV2(42U, original, buffer);
        bool ok = VWheelPacketCodec.TryDecodeInputV2(buffer, out uint seq, out WheelInputState decoded);

        Assert.Equal(24, written);
        Assert.True(ok);
        Assert.Equal(42U, seq);
        Assert.Equal(original, decoded);
    }

    [Fact]
    public void EncodeDecodeHeartbeatV2_RoundtripPreservesTimestamp()
    {
        Span<byte> buffer = stackalloc byte[VWheelPacketCodec.HeartbeatV2Size];
        int written = VWheelPacketCodec.EncodeHeartbeatV2(123456U, buffer);

        Assert.Equal(8, written);
        Assert.True(VWheelPacketCodec.TryDecodeHeartbeatV2(buffer, out uint ts));
        Assert.Equal(123456U, ts);
    }

    [Fact]
    public void EncodeFfbV1_WritesCommandAndIntensity()
    {
        Span<byte> dest = stackalloc byte[2];
        int written = VWheelPacketCodec.EncodeFfbV1(new HapticSignal(HapticSource.DirectInputConstant, 187), dest);

        Assert.Equal(2, written);
        Assert.Equal((byte)1, dest[0]);
        Assert.Equal((byte)187, dest[1]);
    }

    [Fact]
    public void EncodeHapticV2_WritesExpectedHeaderAndFields()
    {
        Span<byte> dest = stackalloc byte[VWheelPacketCodec.HapticV2Size];
        int written = VWheelPacketCodec.EncodeHapticV2(new HapticSignal(HapticSource.Abs, 210, 45), dest);

        Assert.Equal(8, written);
        Assert.Equal(VWheelPacketCodec.MagicByte, dest[0]);
        Assert.Equal(VWheelPacketCodec.ProtocolVersion2, dest[1]);
        Assert.Equal(VWheelPacketCodec.MsgTypeHaptic, dest[2]);
        Assert.Equal((byte)HapticSource.Abs, dest[4]);
        Assert.Equal((byte)210, dest[5]);
        Assert.Equal((ushort)45, BinaryPrimitives.ReadUInt16LittleEndian(dest.Slice(6, 2)));
    }

    [Fact]
    public void EncodeTelemetryV2_WritesExpected32ByteLayout()
    {
        var frame = new TelemetryFrame(
            Rpm: 7500,
            MaxRpm: 8500,
            UpshiftRpm: 8100,
            SpeedKmh: 215.4f,
            Gear: 4,
            FuelPercent: 62,
            StatusFlags: (ushort)(TelemetryStatusFlags.PitLimiter | TelemetryStatusFlags.AbsActive),
            LapDeltaMs: -325,
            TireTempFL: 88, TireTempFR: 90, TireTempRL: 84, TireTempRR: 85,
            TireWearFL: 95, TireWearFR: 94, TireWearRL: 97, TireWearRR: 96);

        Span<byte> dest = stackalloc byte[VWheelPacketCodec.TelemetryV2Size];
        int written = VWheelPacketCodec.EncodeTelemetryV2(in frame, dest);

        Assert.Equal(32, written);
        Assert.Equal(VWheelPacketCodec.MsgTypeTelemetry, dest[2]);
        Assert.Equal((ushort)7500, BinaryPrimitives.ReadUInt16LittleEndian(dest.Slice(4, 2)));
        Assert.Equal((ushort)8500, BinaryPrimitives.ReadUInt16LittleEndian(dest.Slice(6, 2)));
        Assert.Equal((ushort)8100, BinaryPrimitives.ReadUInt16LittleEndian(dest.Slice(8, 2)));
        Assert.Equal((ushort)2154, BinaryPrimitives.ReadUInt16LittleEndian(dest.Slice(10, 2)));
        Assert.Equal((sbyte)4, unchecked((sbyte)dest[12]));
        Assert.Equal((byte)62, dest[13]);
        Assert.Equal(-325, BinaryPrimitives.ReadInt32LittleEndian(dest.Slice(16, 4)));
        Assert.Equal((byte)88, dest[20]);
        Assert.Equal((byte)96, dest[27]);
    }

    [Theory]
    [InlineData(float.NaN)]
    [InlineData(float.PositiveInfinity)]
    [InlineData(float.NegativeInfinity)]
    public void TryDecodeInput_NonFiniteSteeringAngle_ReturnsFalse(float badAngle)
    {
        byte[] v1 = new byte[VWheelPacketCodec.InputV1Size];
        BinaryPrimitives.WriteSingleLittleEndian(v1.AsSpan(0, 4), badAngle);
        Assert.False(VWheelPacketCodec.TryDecodeInputV1(v1, out _));

        byte[] v2 = new byte[VWheelPacketCodec.InputV2Size];
        VWheelPacketCodec.EncodeInputV2(1U, new WheelInputState(badAngle, 0, 0, 0, 0, 0), v2);
        Assert.False(VWheelPacketCodec.TryDecodeInputV2(v2, out _, out _));
    }
}
