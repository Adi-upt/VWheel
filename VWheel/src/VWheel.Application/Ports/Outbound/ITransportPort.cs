namespace VWheel.Application.Ports.Outbound;

public interface ITransportPort : IDisposable
{
    bool Start(Action<ReadOnlyMemory<byte>, string, string> onPacketReceived);

    void Stop();

    void SendToActiveClient(ReadOnlyMemory<byte> payload);
}
