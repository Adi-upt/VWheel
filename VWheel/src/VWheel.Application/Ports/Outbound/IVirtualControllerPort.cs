using VWheel.Domain.Models;

namespace VWheel.Application.Ports.Outbound;

public interface IVirtualControllerPort : IDisposable
{
    bool IsDriverEnabled();

    bool IsFfbSupported(uint deviceId);

    int GetButtonCount(uint deviceId);

    bool Acquire(uint deviceId);

    void Relinquish(uint deviceId);

    void ApplyInput(uint deviceId, int steeringAxisValue, WheelInputState state);

    event Action<HapticSignal>? FfbReceived;
}
