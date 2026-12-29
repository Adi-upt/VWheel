using VWheel.Application.Ports.Outbound;
using VWheel.Domain.Models;

namespace VWheel.Application.Services;

public abstract class TelemetryProviderBase<TRaw> : ITelemetryProviderPort
{
    private readonly TimeSpan _pollInterval;
    private CancellationTokenSource? _cts;
    private Task? _loopTask;

    protected TelemetryProviderBase(TimeSpan? pollInterval = null)
    {
        _pollInterval = pollInterval ?? TimeSpan.FromMilliseconds(16);
    }

    public abstract string Name { get; }

    public void Start(Action<TelemetryFrame> onFrameReceived)
    {
        if (_loopTask != null)
        {
            return;
        }

        _cts = new CancellationTokenSource();
        CancellationToken token = _cts.Token;
        _loopTask = Task.Run(() => RunPollingLoop(onFrameReceived, token), token);
    }

    public void Stop()
    {
        if (_cts == null)
        {
            return;
        }

        _cts.Cancel();
        try
        {
            _loopTask?.Wait(TimeSpan.FromSeconds(1));
        }
        catch (AggregateException)
        {
        }
        finally
        {
            _cts.Dispose();
            _cts = null;
            _loopTask = null;
            OnDisconnected();
        }
    }

    public void Dispose()
    {
        Stop();
        GC.SuppressFinalize(this);
    }

    // Template Method defining the invariant polling lifecycle for any simulator provider.
    protected async Task RunPollingLoop(Action<TelemetryFrame> onFrameReceived, CancellationToken token)
    {
        bool connected = false;
        using var timer = new PeriodicTimer(_pollInterval);

        while (!token.IsCancellationRequested)
        {
            try
            {
                if (!connected)
                {
                    connected = TryConnect();
                    if (!connected)
                    {
                        await timer.WaitForNextTickAsync(token).ConfigureAwait(false);
                        continue;
                    }
                }

                if (TryReadRaw(out TRaw raw))
                {
                    TelemetryFrame frame = MapToFrame(in raw);
                    onFrameReceived(frame);
                }
                else
                {
                    connected = false;
                    OnDisconnected();
                }

                await timer.WaitForNextTickAsync(token).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch
            {
                if (connected)
                {
                    connected = false;
                    OnDisconnected();
                }

                if (!await WaitTickSafeAsync(timer, token).ConfigureAwait(false))
                {
                    break;
                }
            }
        }
    }

    private static async Task<bool> WaitTickSafeAsync(PeriodicTimer timer, CancellationToken token)
    {
        try
        {
            return await timer.WaitForNextTickAsync(token).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            return false;
        }
    }

    protected abstract bool TryConnect();

    protected abstract bool TryReadRaw(out TRaw raw);

    protected abstract TelemetryFrame MapToFrame(in TRaw raw);

    protected virtual void OnDisconnected()
    {
    }
}
