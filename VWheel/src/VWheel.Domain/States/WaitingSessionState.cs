using VWheel.Domain.Enums;

namespace VWheel.Domain.States;

public sealed class WaitingSessionState : ISessionState
{
    public SessionStatus Status => SessionStatus.WaitingForClient;

    public ISessionState HandlePacket(DateTime nowUtc) => new ConnectedSessionState();

    public ISessionState HandleTimeoutCheck(DateTime nowUtc, DateTime lastPacketUtc, TimeSpan timeout) => this;
}
