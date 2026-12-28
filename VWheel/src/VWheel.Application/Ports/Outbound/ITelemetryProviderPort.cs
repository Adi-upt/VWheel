using VWheel.Domain.Models;

namespace VWheel.Application.Ports.Outbound;

public interface ITelemetryProviderPort : IDisposable
{
    string Name { get; }

    void Start(Action<TelemetryFrame> onFrameReceived);

    void Stop();
}
