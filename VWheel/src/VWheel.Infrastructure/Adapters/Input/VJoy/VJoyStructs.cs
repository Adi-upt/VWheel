using System.Runtime.InteropServices;

namespace VWheel.Infrastructure.Adapters.Input.VJoy;

[StructLayout(LayoutKind.Explicit)]
internal struct FfbEffConstant
{
    [FieldOffset(0)]
    public byte EffectBlockIndex;

    [FieldOffset(4)]
    public short Magnitude;
}

[StructLayout(LayoutKind.Explicit)]
internal struct FfbEffPeriod
{
    [FieldOffset(0)]
    public byte EffectBlockIndex;

    [FieldOffset(4)]
    public uint Magnitude;

    [FieldOffset(8)]
    public short Offset;

    [FieldOffset(12)]
    public uint Phase;

    [FieldOffset(16)]
    public uint Period;
}

[StructLayout(LayoutKind.Explicit)]
internal struct FfbEffCond
{
    [FieldOffset(0)]
    public byte EffectBlockIndex;

    [FieldOffset(4)]
    [MarshalAs(UnmanagedType.Bool)]
    public bool IsY;

    [FieldOffset(8)]
    public short CenterPointOffset;

    [FieldOffset(12)]
    public short PosCoeff;

    [FieldOffset(16)]
    public short NegCoeff;

    [FieldOffset(20)]
    public uint PosSatur;

    [FieldOffset(24)]
    public uint NegSatur;

    [FieldOffset(28)]
    public int DeadBand;
}
