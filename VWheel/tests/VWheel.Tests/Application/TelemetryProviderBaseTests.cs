using VWheel.Application.Services;
using VWheel.Domain.Models;
using Xunit;

namespace VWheel.Tests.Application;

public class TelemetryProviderBaseTests
{
    [Fact]
    public async Task RepeatedExceptions_AreThrottledByPollInterval()
    {
        using var provider = new AlwaysThrowingProvider(TimeSpan.FromMilliseconds(40));
        provider.Start(_ => { });

        await Task.Delay(180);
        provider.Stop();

        // Without catch-block throttling, this would reach tens of thousands of iterations.
        Assert.InRange(provider.Attempts, 1, 10);
    }

    private sealed class AlwaysThrowingProvider : TelemetryProviderBase<int>
    {
        public int Attempts { get; private set; }

        public AlwaysThrowingProvider(TimeSpan interval)
            : base(interval)
        {
        }

        public override string Name => "Throwing";

        protected override bool TryConnect()
        {
            Attempts++;
            throw new InvalidOperationException("Simulated failure");
        }

        protected override bool TryReadRaw(out int raw)
        {
            raw = 0;
            return false;
        }

        protected override TelemetryFrame MapToFrame(in int raw) => default;
    }
}
