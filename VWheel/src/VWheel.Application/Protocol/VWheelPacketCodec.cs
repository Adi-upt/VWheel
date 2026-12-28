using System.Buffers.Binary;
using VWheel.Domain.Models;

namespace VWheel.Application.Protocol;

public static class VWheelPacketCodec
{
    public const int InputV1Size = 14;
    public const int FfbV1Size = 2;
    public const byte FfbCommandId = 1;

    public static bool TryDecodeInputV1(ReadOnlySpan<byte> buffer, out WheelInputState state)
    {
        if (buffer.Length != InputV1Size)
        {
            state = default;
            return false;
        }

        float steeringAngle = BinaryPrimitives.ReadSingleLittleEndian(buffer[..4]);
        ushort throttle = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(4, 2));
        ushort brake = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(6, 2));
        ushort clutch = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(8, 2));
        uint buttons = BinaryPrimitives.ReadUInt32LittleEndian(buffer.Slice(10, 4));

        state = new WheelInputState(steeringAngle, throttle, brake, clutch, 0, buttons);
        return true;
    }

    public static int EncodeFfbV1(HapticSignal signal, Span<byte> destination)
    {
        if (destination.Length < FfbV1Size)
        {
            throw new ArgumentException($"Destination buffer must be at least {FfbV1Size} bytes.", nameof(destination));
        }

        destination[0] = FfbCommandId;
        destination[1] = signal.Intensity;
        return FfbV1Size;
    }
}
