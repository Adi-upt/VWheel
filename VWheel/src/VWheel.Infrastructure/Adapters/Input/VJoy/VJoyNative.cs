using System.Runtime.InteropServices;

namespace VWheel.Infrastructure.Adapters.Input.VJoy;

internal static class VJoyNative
{
    private const string DllName = "vJoyInterface.dll";

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    internal delegate void WrapFfbCbFunc(IntPtr data, IntPtr userData);

    [DllImport(DllName, EntryPoint = "vJoyEnabled", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool vJoyEnabled();

    [DllImport(DllName, EntryPoint = "GetVJDStatus", CallingConvention = CallingConvention.Cdecl)]
    internal static extern int GetVJDStatus(uint rID);

    [DllImport(DllName, EntryPoint = "AcquireVJD", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool AcquireVJD(uint rID);

    [DllImport(DllName, EntryPoint = "RelinquishVJD", CallingConvention = CallingConvention.Cdecl)]
    internal static extern void RelinquishVJD(uint rID);

    [DllImport(DllName, EntryPoint = "GetVJDButtonNumber", CallingConvention = CallingConvention.Cdecl)]
    internal static extern int GetVJDButtonNumber(uint rID);

    [DllImport(DllName, EntryPoint = "SetAxis", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool SetAxis(int value, uint rID, HidUsage axis);

    [DllImport(DllName, EntryPoint = "SetBtn", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool SetBtn([MarshalAs(UnmanagedType.Bool)] bool value, uint rID, byte nBtn);

    [DllImport(DllName, EntryPoint = "UpdateVJD", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool UpdateVJD(uint rID, ref JoystickPositionV2 pData);

    [DllImport(DllName, EntryPoint = "IsDeviceFfb", CallingConvention = CallingConvention.Cdecl)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool IsDeviceFfb(uint rID);

    [DllImport(DllName, EntryPoint = "FfbRegisterGenCB", CallingConvention = CallingConvention.Cdecl)]
    internal static extern void FfbRegisterGenCB(WrapFfbCbFunc cb, IntPtr data);

    [DllImport(DllName, EntryPoint = "Ffb_h_Type", CallingConvention = CallingConvention.Cdecl)]
    internal static extern uint Ffb_h_Type(IntPtr packet, ref FfbPacketType type);

    [DllImport(DllName, EntryPoint = "Ffb_h_Eff_Constant", CallingConvention = CallingConvention.Cdecl)]
    internal static extern uint Ffb_h_Eff_Constant(IntPtr packet, ref FfbEffConstant effect);

    [DllImport(DllName, EntryPoint = "Ffb_h_Eff_Period", CallingConvention = CallingConvention.Cdecl)]
    internal static extern uint Ffb_h_Eff_Period(IntPtr packet, ref FfbEffPeriod effect);

    [DllImport(DllName, EntryPoint = "Ffb_h_Eff_Cond", CallingConvention = CallingConvention.Cdecl)]
    internal static extern uint Ffb_h_Eff_Cond(IntPtr packet, ref FfbEffCond effect);
}
