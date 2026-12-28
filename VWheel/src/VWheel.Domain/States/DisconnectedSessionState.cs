using VWheel.Domain.Enums;

namespace VWheel.Domain.States;

public sealed class DisconnectedSessionState : ISessionState
{
    public SessionStatus Status => SessionStatus.Disconnected;

    public ISessionState HandlePacket(DateTime nowUtc) => new ConnectedSessionState();

    public ISessionState HandleTimeoutCheck(DateTime nowUtc, DateTime lastPacketUtc, TimeSpan timeout) => this;
}
