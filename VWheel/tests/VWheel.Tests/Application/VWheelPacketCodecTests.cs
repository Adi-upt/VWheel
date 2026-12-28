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
    public void EncodeFfbV1_WritesCommandAndIntensity()
    {
        Span<byte> dest = stackalloc byte[2];
        int written = VWheelPacketCodec.EncodeFfbV1(new HapticSignal(HapticSource.DirectInputConstant, 187), dest);

        Assert.Equal(2, written);
        Assert.Equal((byte)1, dest[0]);
        Assert.Equal((byte)187, dest[1]);
    }
}
