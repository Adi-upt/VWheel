using System.Buffers.Binary;
using System.Net;
using System.Net.Sockets;
using VWheel.Application.Ports.Outbound;
using VWheel.Application.Protocol;

namespace VWheel.Infrastructure.Adapters.Network;

public sealed class DualTransportAdapter : ITransportPort
{
    public const int ListenPort = 11000;
    public const int ClientOutboundUdpPort = 11002;
    private const int MaxPacketSize = 64;
    private static readonly TimeSpan TcpReadTimeout = TimeSpan.FromSeconds(3);

    private readonly int _listenPort;
    private UdpClient? _udpClient;
    private TcpListener? _tcpListener;
    private Thread? _udpReceiveThread;
    private CancellationTokenSource? _cts;
    private Task? _tcpAcceptTask;

    private volatile bool _isRunning;
    private IPEndPoint? _activeUdpEndpoint;
    private TcpClient? _activeTcpClient;
    private NetworkStream? _activeTcpStream;
    private readonly object _tcpWriteLock = new();
    private readonly object _clientsLock = new();
    private readonly HashSet<TcpClient> _openClients = [];
    private bool _disposed;

    public DualTransportAdapter(int listenPort = ListenPort)
    {
        _listenPort = listenPort;
    }

    public bool Start(Action<ReadOnlyMemory<byte>, string, string> onPacketReceived)
    {
        if (_isRunning)
        {
            return true;
        }

        UdpClient? udp = null;
        TcpListener? listener = null;
        CancellationTokenSource? cts = null;

        try
        {
            udp = new UdpClient(_listenPort);
            udp.Client.ReceiveBufferSize = 4096;

            listener = new TcpListener(IPAddress.Any, _listenPort);
            listener.Start();

            cts = new CancellationTokenSource();
            CancellationToken token = cts.Token;

            _udpClient = udp;
            _tcpListener = listener;
            _cts = cts;
            _isRunning = true;

            _udpReceiveThread = new Thread(() => UdpReceiveLoop(onPacketReceived))
            {
                IsBackground = true,
                Priority = ThreadPriority.Highest,
                Name = "VWheel.UdpReceive"
            };
            _udpReceiveThread.Start();

            _tcpAcceptTask = Task.Run(() => TcpAcceptLoop(onPacketReceived, token), token);
            return true;
        }
        catch (SocketException)
        {
            _isRunning = false;
            try { listener?.Stop(); } catch { }
            try { udp?.Close(); udp?.Dispose(); } catch { }
            cts?.Dispose();
            _udpClient = null;
            _tcpListener = null;
            _cts = null;
            return false;
        }
        catch
        {
            _isRunning = false;
            try { listener?.Stop(); } catch { }
            try { udp?.Close(); udp?.Dispose(); } catch { }
            cts?.Dispose();
            _udpClient = null;
            _tcpListener = null;
            _cts = null;
            return false;
        }
    }

    public void Stop()
    {
        _isRunning = false;
        Volatile.Write(ref _activeUdpEndpoint, null);

        _cts?.Cancel();
        CloseAllTcpClients();

        TcpListener? listener = Interlocked.Exchange(ref _tcpListener, null);
        try
        {
            listener?.Stop();
        }
        catch
        {
        }

        UdpClient? udp = Interlocked.Exchange(ref _udpClient, null);
        udp?.Close();
        udp?.Dispose();

        if (_udpReceiveThread != null && _udpReceiveThread.IsAlive)
        {
            _udpReceiveThread.Join(TimeSpan.FromMilliseconds(500));
        }

        try
        {
            _tcpAcceptTask?.Wait(TimeSpan.FromMilliseconds(500));
        }
        catch (AggregateException)
        {
        }

        _cts?.Dispose();
        _cts = null;
        _udpReceiveThread = null;
        _tcpAcceptTask = null;
    }

    public void SendToActiveClient(ReadOnlyMemory<byte> payload)
    {
        if (!_isRunning || payload.IsEmpty)
        {
            return;
        }

        // Prefer active TCP (USB ADB) link when connected.
        NetworkStream? tcpStream = Volatile.Read(ref _activeTcpStream);
        if (tcpStream != null)
        {
            try
            {
                Span<byte> lenPrefix = stackalloc byte[2];
                BinaryPrimitives.WriteUInt16LittleEndian(lenPrefix, (ushort)payload.Length);
                lock (_tcpWriteLock)
                {
                    NetworkStream? current = Volatile.Read(ref _activeTcpStream);
                    if (current != null)
                    {
                        current.Write(lenPrefix);
                        current.Write(payload.Span);
                    }
                }
                return;
            }
            catch
            {
                CloseActiveTcpClient();
            }
        }

        UdpClient? udp = _udpClient;
        IPEndPoint? endpoint = Volatile.Read(ref _activeUdpEndpoint);
        if (udp == null || endpoint == null)
        {
            return;
        }

        try
        {
            udp.Client.SendTo(payload.Span, SocketFlags.None, endpoint);
        }
        catch
        {
        }
    }

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        Stop();
    }

    private void UdpReceiveLoop(Action<ReadOnlyMemory<byte>, string, string> onPacketReceived)
    {
        byte[] buffer = new byte[MaxPacketSize];
        byte[] drainBuffer = new byte[MaxPacketSize];
        EndPoint remoteEp = new IPEndPoint(IPAddress.Any, 0);

        while (_isRunning)
        {
            UdpClient? client = _udpClient;
            if (client == null)
            {
                break;
            }

            try
            {
                Socket socket = client.Client;
                int bytesRead = socket.ReceiveFrom(buffer, ref remoteEp);

                // Drain queued stale INPUT packets while preserving any HEARTBEAT immediately.
                while (socket.Available > 0)
                {
                    EndPoint drainEp = new IPEndPoint(IPAddress.Any, 0);
                    int nextRead = socket.ReceiveFrom(drainBuffer, ref drainEp);

                    bool isNextInput = IsInputPacket(drainBuffer.AsSpan(0, nextRead));
                    bool isCurrentInput = IsInputPacket(buffer.AsSpan(0, bytesRead));

                    if (!isCurrentInput)
                    {
                        DispatchUdpPacket(buffer, bytesRead, remoteEp, onPacketReceived);
                    }

                    if (!isNextInput)
                    {
                        DispatchUdpPacket(drainBuffer, nextRead, drainEp, onPacketReceived);
                        bytesRead = 0;
                        break;
                    }

                    Buffer.BlockCopy(drainBuffer, 0, buffer, 0, nextRead);
                    bytesRead = nextRead;
                    remoteEp = drainEp;
                }

                if (bytesRead > 0)
                {
                    DispatchUdpPacket(buffer, bytesRead, remoteEp, onPacketReceived);
                }
            }
            catch (SocketException)
            {
                if (!_isRunning)
                {
                    break;
                }
            }
            catch (ObjectDisposedException)
            {
                break;
            }
        }
    }

    private void DispatchUdpPacket(
        byte[] buffer,
        int length,
        EndPoint remoteEp,
        Action<ReadOnlyMemory<byte>, string, string> onPacketReceived)
    {
        if (remoteEp is not IPEndPoint ipEp)
        {
            return;
        }

        // Ignore UDP packets if a USB ADB TCP client is actively driving.
        if (Volatile.Read(ref _activeTcpClient) != null)
        {
            return;
        }

        IPEndPoint? current = Volatile.Read(ref _activeUdpEndpoint);
        if (current == null || !current.Address.Equals(ipEp.Address))
        {
            Volatile.Write(ref _activeUdpEndpoint, new IPEndPoint(ipEp.Address, ClientOutboundUdpPort));
        }

        onPacketReceived(buffer.AsMemory(0, length), ipEp.ToString(), "UDP (Wi-Fi/LAN)");
    }

    private async Task TcpAcceptLoop(
        Action<ReadOnlyMemory<byte>, string, string> onPacketReceived,
        CancellationToken token)
    {
        while (_isRunning && !token.IsCancellationRequested)
        {
            TcpListener? listener = _tcpListener;
            if (listener == null)
            {
                break;
            }

            try
            {
                TcpClient client = await listener.AcceptTcpClientAsync(token).ConfigureAwait(false);
                client.NoDelay = true;
                client.ReceiveBufferSize = 4096;
                client.SendBufferSize = 4096;

                lock (_clientsLock)
                {
                    _openClients.Add(client);
                }

                _ = Task.Run(() => HandleTcpClientAsync(client, onPacketReceived, token), token);
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (ObjectDisposedException)
            {
                break;
            }
            catch (SocketException)
            {
                if (!_isRunning)
                {
                    break;
                }
            }
        }
    }

    private async Task HandleTcpClientAsync(
        TcpClient client,
        Action<ReadOnlyMemory<byte>, string, string> onPacketReceived,
        CancellationToken token)
    {
        byte[] lengthBuffer = new byte[2];
        byte[] payloadBuffer = new byte[256];
        bool promoted = false;
        string remoteLabel = "127.0.0.1";

        try
        {
            remoteLabel = client.Client.RemoteEndPoint?.ToString() ?? "127.0.0.1";
            NetworkStream stream = client.GetStream();

            while (_isRunning && !token.IsCancellationRequested && client.Connected)
            {
                if (!await ReadExactWithTimeoutAsync(stream, lengthBuffer, token).ConfigureAwait(false))
                {
                    break;
                }

                ushort length = BinaryPrimitives.ReadUInt16LittleEndian(lengthBuffer);
                if (length == 0 || length > payloadBuffer.Length)
                {
                    break;
                }

                if (!await ReadExactWithTimeoutAsync(stream, payloadBuffer.AsMemory(0, length), token).ConfigureAwait(false))
                {
                    break;
                }

                // Promote only after receiving a valid frame so empty USB probes never disrupt active sessions.
                if (!promoted)
                {
                    PromoteActiveTcpClient(client, stream);
                    promoted = true;
                }

                onPacketReceived(payloadBuffer.AsMemory(0, length), remoteLabel, "TCP (USB ADB)");
            }
        }
        catch
        {
        }
        finally
        {
            if (promoted && ReferenceEquals(Volatile.Read(ref _activeTcpClient), client))
            {
                CloseActiveTcpClient();
            }

            RemoveAndDisposeClient(client);
        }
    }

    private void PromoteActiveTcpClient(TcpClient client, NetworkStream stream)
    {
        TcpClient? previous;
        lock (_tcpWriteLock)
        {
            previous = _activeTcpClient;
            _activeTcpClient = client;
            _activeTcpStream = stream;
        }

        if (previous != null && !ReferenceEquals(previous, client))
        {
            RemoveAndDisposeClient(previous);
        }
    }

    private void CloseActiveTcpClient()
    {
        TcpClient? client;
        lock (_tcpWriteLock)
        {
            _activeTcpStream = null;
            client = Interlocked.Exchange(ref _activeTcpClient, null);
        }

        if (client != null)
        {
            RemoveAndDisposeClient(client);
        }
    }

    private void CloseAllTcpClients()
    {
        List<TcpClient> clientsToClose;
        lock (_tcpWriteLock)
        {
            _activeTcpStream = null;
            _activeTcpClient = null;
        }

        lock (_clientsLock)
        {
            clientsToClose = [.. _openClients];
            _openClients.Clear();
        }

        foreach (TcpClient client in clientsToClose)
        {
            try
            {
                client.Close();
                client.Dispose();
            }
            catch
            {
            }
        }
    }

    private void RemoveAndDisposeClient(TcpClient client)
    {
        lock (_clientsLock)
        {
            _openClients.Remove(client);
        }

        try
        {
            client.Close();
            client.Dispose();
        }
        catch
        {
        }
    }

    private static async Task<bool> ReadExactWithTimeoutAsync(
        NetworkStream stream,
        Memory<byte> buffer,
        CancellationToken shutdownToken)
    {
        using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(shutdownToken);
        timeoutCts.CancelAfter(TcpReadTimeout);

        int totalRead = 0;
        while (totalRead < buffer.Length)
        {
            int read = await stream.ReadAsync(buffer[totalRead..], timeoutCts.Token).ConfigureAwait(false);
            if (read == 0)
            {
                return false;
            }

            totalRead += read;
        }

        return true;
    }

    private static bool IsInputPacket(ReadOnlySpan<byte> span)
    {
        if (span.Length == VWheelPacketCodec.InputV1Size)
        {
            return true;
        }

        return VWheelPacketCodec.TryGetMessageType(span, out _, out byte msgType) &&
               msgType == VWheelPacketCodec.MsgTypeInput;
    }
}
