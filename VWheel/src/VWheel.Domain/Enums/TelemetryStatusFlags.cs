namespace VWheel.Domain.Enums;

[Flags]
public enum TelemetryStatusFlags : ushort
{
    None = 0,
    PitLimiter = 1 << 0,
    AbsActive = 1 << 1,
    TcActive = 1 << 2,
    DrsAvailable = 1 << 3,
    DrsActive = 1 << 4,
    FlagYellow = 1 << 5,
    FlagBlue = 1 << 6,
    FlagGreen = 1 << 7,
    FlagCheckered = 1 << 8,
    FlagBlack = 1 << 9,
    InMenusOrPaused = 1 << 10
}
