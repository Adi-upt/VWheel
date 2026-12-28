namespace VWheel.Application.Ports.Outbound;

public interface ITransportPort : IDisposable
{
    void Start(Action<ReadOnlyMemory<byte>, string> onDatagramReceived);

    void Stop();

    void SendToActiveClient(ReadOnlyMemory<byte> payload);
}
