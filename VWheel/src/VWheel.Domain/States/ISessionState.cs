using VWheel.Domain.Enums;

namespace VWheel.Domain.States;

public interface ISessionState
{
    SessionStatus Status { get; }

    ISessionState HandlePacket(DateTime nowUtc);

    ISessionState HandleTimeoutCheck(DateTime nowUtc, DateTime lastPacketUtc, TimeSpan timeout);
}
