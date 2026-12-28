using VWheel.Domain.Models;

namespace VWheel.Domain.Strategies;

public interface ITelemetryHapticsStrategy
{
    HapticSignal? Evaluate(in TelemetryFrame frame, long nowMs);

    void Reset();
}
