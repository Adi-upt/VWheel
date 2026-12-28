using VWheel.Application.Services;
using VWheel.Desktop.Forms;
using VWheel.Domain.Strategies;
using VWheel.Infrastructure.Adapters.Input.VJoy;
using VWheel.Infrastructure.Adapters.Network;
using VWheel.Infrastructure.Adapters.Persistence;

namespace VWheel.Desktop;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        ApplicationConfiguration.Initialize();

        var controller = new VJoyControllerAdapter();
        var transport = new UdpTransportAdapter();
        var beacon = new LanBeaconAdapter();
        var configRepository = new JsonConfigRepositoryAdapter();
        var localization = new InMemoryLocalizationAdapter();
        var steeringStrategy = new LinearSteeringStrategy();

        using var sessionService = new WheelSessionService(
            controller,
            transport,
            beacon,
            configRepository,
            localization,
            steeringStrategy);

        System.Windows.Forms.Application.Run(new MainForm(sessionService));
    }
}
