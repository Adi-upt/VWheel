using System.Diagnostics;
using VWheel.Application.Ports.Inbound;
using VWheel.Application.Ports.Outbound;
using VWheel.Application.Protocol;
using VWheel.Domain.Enums;
using VWheel.Domain.Models;
using VWheel.Domain.States;
using VWheel.Domain.Strategies;

namespace VWheel.Application.Services;

public sealed class WheelSessionService : IWheelServerUseCase
{
    private const byte MinFfbIntensityThreshold = 15;
    private const long FfbThrottleMilliseconds = 15;
    private static readonly TimeSpan DisconnectTimeout = TimeSpan.FromSeconds(2);
    private static readonly TimeSpan WatchdogInterval = TimeSpan.FromSeconds(1);

    private readonly IVirtualControllerPort _controller;
    private readonly ITransportPort _transport;
    private readonly IBeaconPort _beacon;
    private readonly IConfigRepositoryPort _configRepository;
    private readonly ILocalizationPort _localization;
    private readonly ISteeringCurveStrategy _steeringStrategy;
    private readonly Func<DateTime> _utcNow;

    private readonly object _stateLock = new();
    private AppConfig _config;
    private ISessionState _sessionState = new WaitingSessionState();
    private bool _isControllerAcquired;
    private long _lastPacketTicks;
    private long _lastFfbTimestamp;
    private SessionSnapshot _snapshot;
    private CancellationTokenSource? _watchdogCts;
    private Task? _watchdogTask;
    private bool _isRunning;
    private bool _disposed;

    public WheelSessionService(
        IVirtualControllerPort controller,
        ITransportPort transport,
        IBeaconPort beacon,
        IConfigRepositoryPort configRepository,
        ILocalizationPort localization,
        ISteeringCurveStrategy steeringStrategy,
        Func<DateTime>? utcNow = null)
    {
        _controller = controller;
        _transport = transport;
        _beacon = beacon;
        _configRepository = configRepository;
        _localization = localization;
        _steeringStrategy = steeringStrategy;
        _utcNow = utcNow ?? (() => DateTime.UtcNow);

        _config = _configRepository.Load();
        _localization.SetLanguage(_config.Language);

        _snapshot = new SessionSnapshot(
            SessionStatus.WaitingForClient,
            _controller.IsFfbSupported(_config.DeviceId),
            default,
            string.Empty,
            _utcNow());

        _controller.FfbReceived += OnFfbReceived;
    }

    public bool IsRunning => Volatile.Read(ref _isRunning);

    public bool CheckInitialSetupRequired()
    {
        if (!_controller.IsDriverEnabled())
        {
            return false;
        }

        bool hasFfb = _controller.IsFfbSupported(_config.DeviceId);
        int buttonCount = _controller.GetButtonCount(_config.DeviceId);
        return !hasFfb || buttonCount < 32;
    }

    public bool Start(out string? errorKey)
    {
        errorKey = null;
        if (IsRunning)
        {
            return true;
        }

        if (!_controller.IsDriverEnabled())
        {
            errorKey = "vjoy_err";
            return false;
        }

        Volatile.Write(ref _isRunning, true);
        UpdateSnapshot(
            SessionStatus.WaitingForClient,
            _controller.IsFfbSupported(_config.DeviceId),
            default,
            string.Empty,
            _utcNow());

        _transport.Start(OnDatagramReceived);
        _beacon.Start();

        _watchdogCts = new CancellationTokenSource();
        CancellationToken token = _watchdogCts.Token;
        _watchdogTask = Task.Run(() => RunWatchdogLoop(token), token);

        return true;
    }

    public void Stop()
    {
        if (!IsRunning)
        {
            return;
        }

        Volatile.Write(ref _isRunning, false);

        if (_watchdogCts != null)
        {
            _watchdogCts.Cancel();
            try
            {
                _watchdogTask?.Wait(TimeSpan.FromSeconds(1));
            }
            catch (AggregateException)
            {
            }
            finally
            {
                _watchdogCts.Dispose();
                _watchdogCts = null;
                _watchdogTask = null;
            }
        }

        _beacon.Stop();
        _transport.Stop();

        lock (_stateLock)
        {
            if (_isControllerAcquired)
            {
                _controller.Relinquish(_config.DeviceId);
                _isControllerAcquired = false;
            }

            _sessionState = new WaitingSessionState();
        }
    }

    public SessionSnapshot GetSnapshot() => Volatile.Read(ref _snapshot);

    public void ToggleLanguage()
    {
        string nextLang = _localization.CurrentLanguage == "en" ? "es" : "en";
        _localization.SetLanguage(nextLang);

        lock (_stateLock)
        {
            _config = _config with { Language = nextLang };
            _configRepository.Save(_config);
        }
    }

    public string GetText(string key) => _localization.Get(key);

    public void Dispose()
    {
        if (_disposed)
        {
            return;
        }

        _disposed = true;
        _controller.FfbReceived -= OnFfbReceived;
        Stop();
        _beacon.Dispose();
        _transport.Dispose();
        _controller.Dispose();
    }

    private void OnDatagramReceived(ReadOnlyMemory<byte> data, string remoteEndpoint)
    {
        if (!VWheelPacketCodec.TryDecodeInputV1(data.Span, out WheelInputState input))
        {
            return;
        }

        DateTime now = _utcNow();
        Interlocked.Exchange(ref _lastPacketTicks, now.Ticks);

        SessionStatus status;
        bool hasFfb;
        int steeringAxis = _steeringStrategy.MapAngleToAxis(input.SteeringAngle, _config.EffectiveCalibration);

        lock (_stateLock)
        {
            _sessionState = _sessionState.HandlePacket(now);
            status = _sessionState.Status;

            if (!_isControllerAcquired)
            {
                _isControllerAcquired = _controller.Acquire(_config.DeviceId);
            }

            if (_isControllerAcquired)
            {
                _controller.ApplyInput(_config.DeviceId, steeringAxis, input);
            }

            hasFfb = _controller.IsFfbSupported(_config.DeviceId);
        }

        UpdateSnapshot(status, hasFfb, input, remoteEndpoint, now);
    }

    private void OnFfbReceived(HapticSignal signal)
    {
        if (!IsRunning || signal.Intensity <= MinFfbIntensityThreshold)
        {
            return;
        }

        long nowTimestamp = Stopwatch.GetTimestamp();
        long previousTimestamp = Interlocked.Read(ref _lastFfbTimestamp);
        long minIntervalTicks = (long)(Stopwatch.Frequency * (FfbThrottleMilliseconds / 1000.0));

        if (nowTimestamp - previousTimestamp < minIntervalTicks)
        {
            return;
        }

        if (Interlocked.CompareExchange(ref _lastFfbTimestamp, nowTimestamp, previousTimestamp) != previousTimestamp)
        {
            return;
        }

        byte[] payload = new byte[VWheelPacketCodec.FfbV1Size];
        VWheelPacketCodec.EncodeFfbV1(signal, payload);
        _transport.SendToActiveClient(payload);
    }

    private async Task RunWatchdogLoop(CancellationToken token)
    {
        using var timer = new PeriodicTimer(WatchdogInterval);
        while (!token.IsCancellationRequested)
        {
            try
            {
                if (!await timer.WaitForNextTickAsync(token).ConfigureAwait(false))
                {
                    break;
                }

                CheckTimeout();
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }
    }

    internal void CheckTimeout()
    {
        DateTime now = _utcNow();
        long ticks = Interlocked.Read(ref _lastPacketTicks);
        if (ticks == 0)
        {
            return;
        }

        var lastPacket = new DateTime(ticks, DateTimeKind.Utc);
        bool transitionedToDisconnected = false;
        bool hasFfb = false;

        lock (_stateLock)
        {
            SessionStatus previousStatus = _sessionState.Status;
            _sessionState = _sessionState.HandleTimeoutCheck(now, lastPacket, DisconnectTimeout);

            if (previousStatus == SessionStatus.Connected && _sessionState.Status == SessionStatus.Disconnected)
            {
                if (_isControllerAcquired)
                {
                    _controller.Relinquish(_config.DeviceId);
                    _isControllerAcquired = false;
                }

                hasFfb = _controller.IsFfbSupported(_config.DeviceId);
                transitionedToDisconnected = true;
            }
        }

        if (transitionedToDisconnected)
        {
            UpdateSnapshot(SessionStatus.Disconnected, hasFfb, default, string.Empty, now);
        }
    }

    private void UpdateSnapshot(
        SessionStatus status,
        bool hasFfbSupport,
        WheelInputState input,
        string remoteEndpointLabel,
        DateTime lastUpdateUtc)
    {
        Volatile.Write(
            ref _snapshot,
            new SessionSnapshot(status, hasFfbSupport, input, remoteEndpointLabel, lastUpdateUtc));
    }
}
