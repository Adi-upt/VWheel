using VWheel.Domain.Enums;

namespace VWheel.Domain.States;

public sealed class ConnectedSessionState : ISessionState
{
    public SessionStatus Status => SessionStatus.Connected;

    public ISessionState HandlePacket(DateTime nowUtc) => this;

    public ISessionState HandleTimeoutCheck(DateTime nowUtc, DateTime lastPacketUtc, TimeSpan timeout)
    {
        if (nowUtc - lastPacketUtc > timeout)
        {
            return new DisconnectedSessionState();
        }

        return this;
    }
}
