using VWheel.Domain.Enums;

namespace VWheel.Domain.Models;

public sealed record SessionSnapshot(
    SessionStatus Status,
    bool HasFfbSupport,
    WheelInputState Input,
    string RemoteEndpointLabel,
    DateTime LastUpdateUtc);
