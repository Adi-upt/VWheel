using System.Runtime.InteropServices;

namespace VWheel.Infrastructure.Adapters.Input.VJoy;

[StructLayout(LayoutKind.Sequential)]
internal struct JoystickPositionV2
{
    public byte bDevice;
    public int Throttle;
    public int Rudder;
    public int Aileron;
    public int AxisX;
    public int AxisY;
    public int AxisZ;
    public int AxisXRot;
    public int AxisYRot;
    public int AxisZRot;
    public int Slider;
    public int Dial;
    public int Wheel;
    public int Accelerator;
    public int Brake;
    public int Clutch;
    public int Steering;
    public int AxisVX;
    public int AxisVY;
    public uint Buttons;
    public uint bHats;
    public uint bHatsEx1;
    public uint bHatsEx2;
    public uint bHatsEx3;
    public uint ButtonsEx1;
    public uint ButtonsEx2;
    public uint ButtonsEx3;
    public int AxisVZ;
    public int AxisVBRX;
    public int AxisVBRY;
    public int AxisVBRZ;
}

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
