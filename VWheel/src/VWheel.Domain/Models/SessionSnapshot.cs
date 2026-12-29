using VWheel.Domain.Enums;

namespace VWheel.Domain.Models;

public sealed record SessionSnapshot(
    SessionStatus Status,
    bool HasFfbSupport,
    WheelInputState Input,
    string RemoteEndpointLabel,
    DateTime LastUpdateUtc,
    string TransportMode = "",
    int PacketsPerSecond = 0,
    double MaxPacketGapMs = 0.0,
    string ActiveTelemetrySource = "",
    TelemetryFrame Telemetry = default,
    long FfbPacketsSent = 0,
    byte LastFfbIntensity = 0,
    HapticSource LastHapticSource = HapticSource.DirectInputConstant);
