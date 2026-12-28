using VWheel.Domain.Models;

namespace VWheel.Application.Ports.Inbound;

public interface IWheelServerUseCase : IDisposable
{
    bool IsRunning { get; }

    bool CheckInitialSetupRequired();

    bool Start(out string? errorKey);

    void Stop();

    SessionSnapshot GetSnapshot();

    AxisCalibration GetCalibration();

    void UpdateCalibration(AxisCalibration calibration);

    void ToggleLanguage();

    string GetText(string key);
}
