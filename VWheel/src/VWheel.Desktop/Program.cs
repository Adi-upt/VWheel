using VWheel.Application.Ports.Outbound;
using VWheel.Application.Services;
using VWheel.Desktop.Forms;
using VWheel.Domain.Strategies;
using VWheel.Infrastructure.Adapters.Input.VJoy;
using VWheel.Infrastructure.Adapters.Network;
using VWheel.Infrastructure.Adapters.Persistence;
using VWheel.Infrastructure.Adapters.Telemetry.RaceRoom;
using VWheel.Infrastructure.Adapters.Telemetry.SimHub;

namespace VWheel.Desktop;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        ApplicationConfiguration.Initialize();

        var controller = new VJoyControllerAdapter();
        var transport = new DualTransportAdapter();
        var beacon = new LanBeaconAdapter();
        var configRepository = new JsonConfigRepositoryAdapter();
        var localization = new InMemoryLocalizationAdapter();
        var steeringStrategy = new LinearSteeringStrategy();
        ITelemetryProviderPort[] telemetryProviders =
        [
            new RaceRoomTelemetryAdapter(),
            new SimHubUdpTelemetryAdapter()
        ];

        using var sessionService = new WheelSessionService(
            controller,
            transport,
            beacon,
            configRepository,
            localization,
            steeringStrategy,
            telemetryProviders: telemetryProviders);

        System.Windows.Forms.Application.Run(new MainForm(sessionService));
    }
}
