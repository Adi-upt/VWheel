using VWheel.Domain.Enums;
using VWheel.Domain.States;
using Xunit;

namespace VWheel.Tests.Domain;

public class SessionStateTests
{
    [Fact]
    public void Waiting_TransitionsToConnected_OnPacket()
    {
        ISessionState state = new WaitingSessionState();
        var now = DateTime.UtcNow;

        Assert.Equal(SessionStatus.WaitingForClient, state.Status);
        state = state.HandlePacket(now);
        Assert.Equal(SessionStatus.Connected, state.Status);
    }

    [Fact]
    public void Connected_StaysConnected_WithinTimeout()
    {
        ISessionState state = new ConnectedSessionState();
        var last = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
        var now = last.AddSeconds(1.5);

        state = state.HandleTimeoutCheck(now, last, TimeSpan.FromSeconds(2));
        Assert.Equal(SessionStatus.Connected, state.Status);
    }

    [Fact]
    public void Connected_TransitionsToDisconnected_AfterTimeout()
    {
        ISessionState state = new ConnectedSessionState();
        var last = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
        var now = last.AddSeconds(2.5);

        state = state.HandleTimeoutCheck(now, last, TimeSpan.FromSeconds(2));
        Assert.Equal(SessionStatus.Disconnected, state.Status);
    }

    [Fact]
    public void Disconnected_TransitionsBackToConnected_OnPacket()
    {
        ISessionState state = new DisconnectedSessionState();
        state = state.HandlePacket(DateTime.UtcNow);
        Assert.Equal(SessionStatus.Connected, state.Status);
    }
}
