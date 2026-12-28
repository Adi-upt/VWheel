namespace VWheel.Domain.Models;

public readonly record struct WheelInputState(
    float SteeringAngle,
    ushort Throttle,
    ushort Brake,
    ushort Clutch,
    ushort Handbrake,
    uint Buttons);
