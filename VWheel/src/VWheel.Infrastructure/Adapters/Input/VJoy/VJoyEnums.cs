namespace VWheel.Infrastructure.Adapters.Input.VJoy;

internal enum HidUsage : uint
{
    X = 0x30,
    Y = 0x31,
    Z = 0x32,
    Rx = 0x33,
    Ry = 0x34,
    Rz = 0x35,
    Sl0 = 0x36,
    Sl1 = 0x37
}

internal enum VjdStat
{
    Own = 0,
    Free = 1,
    Busy = 2,
    Miss = 3,
    Unknown = 4
}

internal enum FfbPacketType : uint
{
    EffectReport = 0x01,
    EnvelopeReport = 0x02,
    ConditionReport = 0x03,
    PeriodicReport = 0x04,
    ConstantReport = 0x05,
    RampReport = 0x06,
    CustomReport = 0x07,
    SampleReport = 0x08,
    EffectOperationReport = 0x0A,
    BlockFreeReport = 0x0B,
    DeviceControlReport = 0x0C,
    DeviceGainReport = 0x0D,
    SetCustomReport = 0x0E,
    NewEffectReport = 0x11,
    BlockLoadReport = 0x12,
    PoolReport = 0x13,
    StateReport = 0x14
}
