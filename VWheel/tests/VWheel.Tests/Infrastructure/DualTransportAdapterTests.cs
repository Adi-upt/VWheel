using System.Buffers.Binary;
using System.Net.Sockets;
using VWheel.Application.Protocol;
using VWheel.Infrastructure.Adapters.Network;
using Xunit;

namespace VWheel.Tests.Infrastructure;

public class DualTransportAdapterTests
{
    [Fact]
    public void Start_WhenPortAlreadyBound_ReturnsFalseWithoutThrowing()
    {
        const int testPort = 19111;
        using var first = new DualTransportAdapter(testPort);
        using var second = new DualTransportAdapter(testPort);

        Assert.True(first.Start((_, _, _) => { }));
        Assert.False(second.Start((_, _, _) => { }));
    }

    [Fact]
    public async Task EmptyTcpProbe_DoesNotDisconnectActiveTcpClient()
    {
        const int testPort = 19112;
        using var transport = new DualTransportAdapter(testPort);

        bool started = transport.Start((data, _, _) =>
        {
            if (VWheelPacketCodec.TryDecodeHeartbeatV2(data.Span, out uint ts))
            {
                byte[] echo = new byte[VWheelPacketCodec.HeartbeatV2Size];
                VWheelPacketCodec.EncodeHeartbeatV2(ts, echo);
                transport.SendToActiveClient(echo);
            }
        });
        Assert.True(started);

        using var activeClient = new TcpClient();
        await activeClient.ConnectAsync("127.0.0.1", testPort);
        activeClient.NoDelay = true;
        NetworkStream stream = activeClient.GetStream();

        Assert.Equal(111U, await SendAndReceiveHeartbeatAsync(stream, 111U));

        // Simulate menu USB probe: connect and immediately close without sending any frame.
        using (var probeClient = new TcpClient())
        {
            await probeClient.ConnectAsync("127.0.0.1", testPort);
        }

        await Task.Delay(100);

        // Active client must still be promoted and responsive.
        Assert.Equal(222U, await SendAndReceiveHeartbeatAsync(stream, 222U));
    }

    private static async Task<uint> SendAndReceiveHeartbeatAsync(NetworkStream stream, uint timestampMs)
    {
        byte[] payload = new byte[VWheelPacketCodec.HeartbeatV2Size];
        VWheelPacketCodec.EncodeHeartbeatV2(timestampMs, payload);

        byte[] framed = new byte[2 + payload.Length];
        BinaryPrimitives.WriteUInt16LittleEndian(framed.AsSpan(0, 2), (ushort)payload.Length);
        Buffer.BlockCopy(payload, 0, framed, 2, payload.Length);

        await stream.WriteAsync(framed);
        await stream.FlushAsync();

        byte[] rxLen = new byte[2];
        await stream.ReadExactlyAsync(rxLen);
        ushort len = BinaryPrimitives.ReadUInt16LittleEndian(rxLen);

        byte[] rxPayload = new byte[len];
        await stream.ReadExactlyAsync(rxPayload);

        Assert.True(VWheelPacketCodec.TryDecodeHeartbeatV2(rxPayload, out uint echoedTs));
        return echoedTs;
    }
}
