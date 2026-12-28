using VWheel.Application.Ports.Outbound;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;

namespace VWheel.Infrastructure.Adapters.Input.VJoy;

public sealed class VJoyControllerAdapter : IVirtualControllerPort
{
    // Keep delegate anchored on instance so the GC never collects or relocates it while native code holds the pointer.
    private readonly VJoyNative.WrapFfbCbFunc _ffbCallback;
    private bool _disposed;

    public VJoyControllerAdapter()
    {
        _ffbCallback = HandleFfbPacket;
    }

    public event Action<HapticSignal>? FfbReceived;

    public bool IsDriverEnabled()
    {
        try
        {
            return VJoyNative.vJoyEnabled();
        }
        catch (DllNotFoundException)
        {
            return false;
        }
        catch (BadImageFormatException)
        {
            return false;
        }
    }

    public bool IsFfbSupported(uint deviceId)
    {
        try
        {
            return VJoyNative.IsDeviceFfb(deviceId);
        }
        catch
        {
            return false;
        }
    }

    public int GetButtonCount(uint deviceId)
    {
        try
        {
            return VJoyNative.GetVJDButtonNumber(deviceId);
        }
        catch
        {
            return 0;
        }
    }

    public bool Acquire(uint deviceId)
    {
        try
        {
            var status = (VjdStat)VJoyNative.GetVJDStatus(deviceId);
            if (status != VjdStat.Free && status != VjdStat.Own)
            {
                return false;
            }

            if (!VJoyNative.AcquireVJD(deviceId))
            {
                return false;
            }

            VJoyNative.FfbRegisterGenCB(_ffbCallback, IntPtr.Zero);
            return true;
        }
        catch
        {
            return false;
        }
    }

    public void Relinquish(uint deviceId)
    {
        try
        {
            VJoyNative.RelinquishVJD(deviceId);
        }
        catch
        {
        }
    }

    public void ApplyInput(uint deviceId, int steeringAxisValue, WheelInputState state)
    {
        try
        {
            var position = new JoystickPositionV2
            {
                bDevice = (byte)deviceId,
                AxisX = steeringAxisValue,
                AxisY = state.Throttle,
                AxisZ = state.Brake,
                AxisXRot = state.Clutch,
                AxisYRot = state.Handbrake,
                Buttons = state.Buttons,
                bHats = 0xFFFFFFFF,
                bHatsEx1 = 0xFFFFFFFF,
                bHatsEx2 = 0xFFFFFFFF,
                bHatsEx3 = 0xFFFFFFFF
            };

            VJoyNative.UpdateVJD(deviceId, ref position);
        }
        catch
        {
        }
    }

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        FfbReceived = null;
    }

    private void HandleFfbPacket(IntPtr data, IntPtr userData)
    {
        Action<HapticSignal>? handler = FfbReceived;
        if (handler == null || data == IntPtr.Zero)
        {
            return;
        }

        try
        {
            var type = FfbPacketType.EffectReport;
            if (VJoyNative.Ffb_h_Type(data, ref type) != 0)
            {
                return;
            }

            byte intensity = 0;
            HapticSource source = HapticSource.DirectInputConstant;

            if (type == FfbPacketType.ConstantReport || type == FfbPacketType.EffectReport)
            {
                source = HapticSource.DirectInputConstant;
                var effect = new FfbEffConstant();
                if (VJoyNative.Ffb_h_Eff_Constant(data, ref effect) == 0)
                {
                    float force = MathF.Abs(effect.Magnitude);
                    float normalized = (force / 10000f) * 255f;
                    intensity = (byte)Math.Clamp(normalized * 2f, 0f, 255f);
                }
                else
                {
                    intensity = 150;
                }
            }
            else if (type == FfbPacketType.PeriodicReport)
            {
                source = HapticSource.DirectInputPeriodic;
                var effect = new FfbEffPeriod();
                if (VJoyNative.Ffb_h_Eff_Period(data, ref effect) == 0)
                {
                    float force = effect.Magnitude;
                    float normalized = (force / 10000f) * 255f;
                    intensity = (byte)Math.Clamp(normalized * 1.5f, 0f, 255f);
                }
                else
                {
                    intensity = 80;
                }
            }

            if (intensity > 0)
            {
                handler(new HapticSignal(source, intensity));
            }
        }
        catch
        {
        }
    }
}
