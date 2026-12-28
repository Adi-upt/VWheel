using System.Buffers.Binary;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;

namespace VWheel.Application.Protocol;

public static class VWheelPacketCodec
{
    public const int InputV1Size = 14;
    public const int FfbV1Size = 2;
    public const byte FfbCommandId = 1;

    public const byte MagicByte = 0x56; // 'V'
    public const byte ProtocolVersion2 = 0x02;
    public const int HeaderV2Size = 4;

    public const byte MsgTypeInput = 0x01;
    public const byte MsgTypeHeartbeat = 0x02;
    public const byte MsgTypeHaptic = 0x10;
    public const byte MsgTypeTelemetry = 0x20;

    public const int InputV2Size = 24;
    public const int HeartbeatV2Size = 8;
    public const int HapticV2Size = 8;
    public const int TelemetryV2Size = 32;

    public static bool TryGetMessageType(ReadOnlySpan<byte> buffer, out byte version, out byte msgType)
    {
        if (buffer.Length >= HeaderV2Size && buffer[0] == MagicByte && buffer[1] == ProtocolVersion2)
        {
            version = buffer[1];
            msgType = buffer[2];
            return true;
        }

        version = 0;
        msgType = 0;
        return false;
    }

    public static bool TryDecodeInputV1(ReadOnlySpan<byte> buffer, out WheelInputState state)
    {
        if (buffer.Length != InputV1Size)
        {
            state = default;
            return false;
        }

        float steeringAngle = BinaryPrimitives.ReadSingleLittleEndian(buffer[..4]);
        if (!float.IsFinite(steeringAngle))
        {
            state = default;
            return false;
        }

        ushort throttle = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(4, 2));
        ushort brake = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(6, 2));
        ushort clutch = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(8, 2));
        uint buttons = BinaryPrimitives.ReadUInt32LittleEndian(buffer.Slice(10, 4));

        state = new WheelInputState(steeringAngle, throttle, brake, clutch, 0, buttons);
        return true;
    }

    public static bool TryDecodeInputV2(ReadOnlySpan<byte> buffer, out uint sequence, out WheelInputState state)
    {
        if (buffer.Length != InputV2Size ||
            buffer[0] != MagicByte ||
            buffer[1] != ProtocolVersion2 ||
            buffer[2] != MsgTypeInput)
        {
            sequence = 0;
            state = default;
            return false;
        }

        sequence = BinaryPrimitives.ReadUInt32LittleEndian(buffer.Slice(4, 4));
        float steeringAngle = BinaryPrimitives.ReadSingleLittleEndian(buffer.Slice(8, 4));
        if (!float.IsFinite(steeringAngle))
        {
            sequence = 0;
            state = default;
            return false;
        }

        ushort throttle = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(12, 2));
        ushort brake = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(14, 2));
        ushort clutch = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(16, 2));
        ushort handbrake = BinaryPrimitives.ReadUInt16LittleEndian(buffer.Slice(18, 2));
        uint buttons = BinaryPrimitives.ReadUInt32LittleEndian(buffer.Slice(20, 4));

        state = new WheelInputState(steeringAngle, throttle, brake, clutch, handbrake, buttons);
        return true;
    }

    public static bool TryDecodeHeartbeatV2(ReadOnlySpan<byte> buffer, out uint timestampMs)
    {
        if (buffer.Length != HeartbeatV2Size ||
            buffer[0] != MagicByte ||
            buffer[1] != ProtocolVersion2 ||
            buffer[2] != MsgTypeHeartbeat)
        {
            timestampMs = 0;
            return false;
        }

        timestampMs = BinaryPrimitives.ReadUInt32LittleEndian(buffer.Slice(4, 4));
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

    public static int EncodeHeartbeatV2(uint timestampMs, Span<byte> destination)
    {
        if (destination.Length < HeartbeatV2Size)
        {
            throw new ArgumentException($"Destination buffer must be at least {HeartbeatV2Size} bytes.", nameof(destination));
        }

        WriteHeaderV2(destination, MsgTypeHeartbeat, 0);
        BinaryPrimitives.WriteUInt32LittleEndian(destination.Slice(4, 4), timestampMs);
        return HeartbeatV2Size;
    }

    public static int EncodeHapticV2(HapticSignal signal, Span<byte> destination)
    {
        if (destination.Length < HapticV2Size)
        {
            throw new ArgumentException($"Destination buffer must be at least {HapticV2Size} bytes.", nameof(destination));
        }

        WriteHeaderV2(destination, MsgTypeHaptic, 0);
        destination[4] = (byte)signal.Source;
        destination[5] = signal.Intensity;
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(6, 2), signal.DurationMs);
        return HapticV2Size;
    }

    public static int EncodeTelemetryV2(in TelemetryFrame frame, Span<byte> destination)
    {
        if (destination.Length < TelemetryV2Size)
        {
            throw new ArgumentException($"Destination buffer must be at least {TelemetryV2Size} bytes.", nameof(destination));
        }

        WriteHeaderV2(destination, MsgTypeTelemetry, 0);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(4, 2), frame.Rpm);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(6, 2), frame.MaxRpm);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(8, 2), frame.UpshiftRpm);

        ushort speedX10 = (ushort)Math.Clamp(MathF.Round(frame.SpeedKmh * 10f), 0f, ushort.MaxValue);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(10, 2), speedX10);
        destination[12] = unchecked((byte)frame.Gear);
        destination[13] = frame.FuelPercent;
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(14, 2), frame.StatusFlags);
        BinaryPrimitives.WriteInt32LittleEndian(destination.Slice(16, 4), frame.LapDeltaMs);
        destination[20] = frame.TireTempFL;
        destination[21] = frame.TireTempFR;
        destination[22] = frame.TireTempRL;
        destination[23] = frame.TireTempRR;
        destination[24] = frame.TireWearFL;
        destination[25] = frame.TireWearFR;
        destination[26] = frame.TireWearRL;
        destination[27] = frame.TireWearRR;
        destination.Slice(28, 4).Clear();
        return TelemetryV2Size;
    }

    public static int EncodeInputV2(uint sequence, WheelInputState state, Span<byte> destination)
    {
        if (destination.Length < InputV2Size)
        {
            throw new ArgumentException($"Destination buffer must be at least {InputV2Size} bytes.", nameof(destination));
        }

        WriteHeaderV2(destination, MsgTypeInput, 0);
        BinaryPrimitives.WriteUInt32LittleEndian(destination.Slice(4, 4), sequence);
        BinaryPrimitives.WriteSingleLittleEndian(destination.Slice(8, 4), state.SteeringAngle);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(12, 2), state.Throttle);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(14, 2), state.Brake);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(16, 2), state.Clutch);
        BinaryPrimitives.WriteUInt16LittleEndian(destination.Slice(18, 2), state.Handbrake);
        BinaryPrimitives.WriteUInt32LittleEndian(destination.Slice(20, 4), state.Buttons);
        return InputV2Size;
    }

    private static void WriteHeaderV2(Span<byte> destination, byte msgType, byte flags)
    {
        destination[0] = MagicByte;
        destination[1] = ProtocolVersion2;
        destination[2] = msgType;
        destination[3] = flags;
    }
}
