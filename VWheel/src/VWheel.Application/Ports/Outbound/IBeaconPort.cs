namespace VWheel.Application.Ports.Outbound;

public interface IBeaconPort : IDisposable
{
    void Start();

    void Stop();
}
