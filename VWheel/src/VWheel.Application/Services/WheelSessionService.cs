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
    private const long FfbThrottleMilliseconds = 40;
    private const long TelemetryHapticMinIntervalMilliseconds = 20;
    private const long TelemetryThrottleMilliseconds = 16;
    private static readonly TimeSpan DisconnectTimeout = TimeSpan.FromSeconds(2);
    private static readonly TimeSpan WatchdogInterval = TimeSpan.FromSeconds(1);
    private static readonly TimeSpan PrimaryTelemetryHold = TimeSpan.FromMilliseconds(1500);
    private static readonly TimeSpan TelemetryStaleTimeout = TimeSpan.FromSeconds(3);
    private static readonly TimeSpan GapPeakWindow = TimeSpan.FromSeconds(5);

    private readonly IVirtualControllerPort _controller;
    private readonly ITransportPort _transport;
    private readonly IBeaconPort _beacon;
    private readonly IConfigRepositoryPort _configRepository;
    private readonly ILocalizationPort _localization;
    private readonly ISteeringCurveStrategy _steeringStrategy;
    private readonly ISteeringCurveStrategy _gammaStrategy;
    private readonly ITelemetryHapticsStrategy _telemetryHapticsStrategy;
    private readonly IReadOnlyList<ITelemetryProviderPort> _telemetryProviders;
    private readonly Func<DateTime> _utcNow;

    private readonly object _stateLock = new();
    private AppConfig _config;
    private ISessionState _sessionState = new WaitingSessionState();
    private bool _isControllerAcquired;
    private bool _hasFfbSupport;
    private int _clientProtocolVersion = 1;
    private long _lastPacketTicks;
    private long _lastFfbTimestamp;
    private long _ffbPacketsSent;
    private int _lastFfbIntensity;
    private int _lastHapticSource;
    private long _lastTelemetrySendTimestamp;
    private long _lastInputArrivalTimestamp;
    private long _rateWindowStartTimestamp;
    private long _gapPeakResetTimestamp;
    private int _packetsInCurrentWindow;
    private int _packetsPerSecond;
    private double _maxPacketGapMs;
    private string _transportMode = string.Empty;
    private string _remoteEndpointLabel = string.Empty;
    private WheelInputState _lastInputState;
    private string _activeTelemetrySource = string.Empty;
    private DateTime _lastRaceRoomFrameUtc = DateTime.MinValue;
    private DateTime _lastTelemetryFrameUtc = DateTime.MinValue;
    private TelemetryFrame _lastTelemetryFrame;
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
        Func<DateTime>? utcNow = null,
        IReadOnlyList<ITelemetryProviderPort>? telemetryProviders = null,
        ISteeringCurveStrategy? gammaStrategy = null,
        ITelemetryHapticsStrategy? telemetryHapticsStrategy = null)
    {
        _controller = controller;
        _transport = transport;
        _beacon = beacon;
        _configRepository = configRepository;
        _localization = localization;
        _steeringStrategy = steeringStrategy;
        _gammaStrategy = gammaStrategy ?? new GammaSteeringStrategy();
        _telemetryHapticsStrategy = telemetryHapticsStrategy ?? new SimRacingTelemetryHapticsStrategy();
        _telemetryProviders = telemetryProviders ?? [];
        _utcNow = utcNow ?? (() => DateTime.UtcNow);

        _config = _configRepository.Load();
        _localization.SetLanguage(_config.Language);
        _hasFfbSupport = _controller.IsFfbSupported(_config.DeviceId);

        long startTs = Stopwatch.GetTimestamp();
        _rateWindowStartTimestamp = startTs;
        _gapPeakResetTimestamp = startTs;

        _snapshot = BuildSnapshot(_utcNow());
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

        lock (_stateLock)
        {
            _hasFfbSupport = _controller.IsFfbSupported(_config.DeviceId);
        }

        if (!_transport.Start(OnPacketReceived))
        {
            errorKey = "port_in_use_err";
            return false;
        }

        Volatile.Write(ref _isRunning, true);
        UpdateSnapshot(_utcNow());

        _beacon.Start();

        foreach (ITelemetryProviderPort provider in _telemetryProviders)
        {
            string sourceName = provider.Name;
            provider.Start(frame => OnTelemetryReceived(sourceName, frame));
        }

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

        foreach (ITelemetryProviderPort provider in _telemetryProviders)
        {
            provider.Stop();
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
            _packetsPerSecond = 0;
            _packetsInCurrentWindow = 0;
            _maxPacketGapMs = 0.0;
            _lastInputArrivalTimestamp = 0;
            _transportMode = string.Empty;
            _remoteEndpointLabel = string.Empty;
            _telemetryHapticsStrategy.Reset();
            Interlocked.Exchange(ref _lastFfbTimestamp, 0);
            Interlocked.Exchange(ref _ffbPacketsSent, 0);
            Volatile.Write(ref _lastFfbIntensity, 0);
            Volatile.Write(ref _lastHapticSource, (int)HapticSource.DirectInputConstant);
        }
    }

    public SessionSnapshot GetSnapshot() => Volatile.Read(ref _snapshot) with
    {
        FfbPacketsSent = Interlocked.Read(ref _ffbPacketsSent),
        LastFfbIntensity = (byte)Volatile.Read(ref _lastFfbIntensity),
        LastHapticSource = (HapticSource)Volatile.Read(ref _lastHapticSource)
    };

    public AxisCalibration GetCalibration()
    {
        lock (_stateLock)
        {
            return _config.EffectiveCalibration;
        }
    }

    public void UpdateCalibration(AxisCalibration calibration)
    {
        var sanitized = new AxisCalibration(
            MaxRotationDegrees: Math.Clamp(
                float.IsFinite(calibration.MaxRotationDegrees) ? calibration.MaxRotationDegrees : 360f,
                90f,
                1080f),
            DeadzoneDegrees: Math.Clamp(
                float.IsFinite(calibration.DeadzoneDegrees) ? calibration.DeadzoneDegrees : 0f,
                0f,
                30f),
            Gamma: Math.Clamp(
                float.IsFinite(calibration.Gamma) ? calibration.Gamma : 1.0f,
                0.25f,
                3.0f));

        lock (_stateLock)
        {
            _config = _config with { Calibration = sanitized };
            _configRepository.Save(_config);
        }
    }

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

        foreach (ITelemetryProviderPort provider in _telemetryProviders)
        {
            provider.Dispose();
        }

        _beacon.Dispose();
        _transport.Dispose();
        _controller.Dispose();
    }

    private void OnPacketReceived(ReadOnlyMemory<byte> data, string remoteEndpoint, string transportMode)
    {
        ReadOnlySpan<byte> span = data.Span;

        if (VWheelPacketCodec.TryGetMessageType(span, out _, out byte msgType))
        {
            if (msgType == VWheelPacketCodec.MsgTypeHeartbeat &&
                VWheelPacketCodec.TryDecodeHeartbeatV2(span, out uint timestampMs))
            {
                HandleHeartbeatPacket(timestampMs, remoteEndpoint, transportMode);
                return;
            }

            if (msgType == VWheelPacketCodec.MsgTypeInput &&
                VWheelPacketCodec.TryDecodeInputV2(span, out _, out WheelInputState inputV2))
            {
                HandleInputPacket(inputV2, remoteEndpoint, transportMode, protocolVersion: 2);
                return;
            }

            return;
        }

        if (VWheelPacketCodec.TryDecodeInputV1(span, out WheelInputState inputV1))
        {
            HandleInputPacket(inputV1, remoteEndpoint, transportMode, protocolVersion: 1);
        }
    }

    private void HandleHeartbeatPacket(uint timestampMs, string remoteEndpoint, string transportMode)
    {
        DateTime now = _utcNow();
        Interlocked.Exchange(ref _lastPacketTicks, now.Ticks);
        Volatile.Write(ref _clientProtocolVersion, 2);

        lock (_stateLock)
        {
            _sessionState = _sessionState.HandlePacket(now);
            _remoteEndpointLabel = remoteEndpoint;
            _transportMode = transportMode;

            if (!_isControllerAcquired)
            {
                _isControllerAcquired = _controller.Acquire(_config.DeviceId);
                if (_isControllerAcquired)
                {
                    _hasFfbSupport = _controller.IsFfbSupported(_config.DeviceId);
                }
            }
        }

        byte[] echo = new byte[VWheelPacketCodec.HeartbeatV2Size];
        VWheelPacketCodec.EncodeHeartbeatV2(timestampMs, echo);
        _transport.SendToActiveClient(echo);

        UpdateSnapshot(now);
    }

    private void HandleInputPacket(
        WheelInputState input,
        string remoteEndpoint,
        string transportMode,
        int protocolVersion)
    {
        DateTime now = _utcNow();
        long nowTs = Stopwatch.GetTimestamp();
        Interlocked.Exchange(ref _lastPacketTicks, now.Ticks);
        Volatile.Write(ref _clientProtocolVersion, protocolVersion);

        AxisCalibration cal;
        lock (_stateLock)
        {
            cal = _config.EffectiveCalibration;
        }

        ISteeringCurveStrategy activeCurve =
            (cal.DeadzoneDegrees > 0.001f || MathF.Abs(cal.Gamma - 1.0f) > 0.001f)
                ? _gammaStrategy
                : _steeringStrategy;
        int steeringAxis = activeCurve.MapAngleToAxis(input.SteeringAngle, cal);

        lock (_stateLock)
        {
            _sessionState = _sessionState.HandlePacket(now);
            _remoteEndpointLabel = remoteEndpoint;
            _transportMode = transportMode;
            _lastInputState = input;

            UpdatePacketMetricsLocked(nowTs);

            if (!_isControllerAcquired)
            {
                _isControllerAcquired = _controller.Acquire(_config.DeviceId);
                if (_isControllerAcquired)
                {
                    _hasFfbSupport = _controller.IsFfbSupported(_config.DeviceId);
                }
            }

            if (_isControllerAcquired)
            {
                _controller.ApplyInput(_config.DeviceId, steeringAxis, input);
            }
        }

        UpdateSnapshot(now);
    }

    private void UpdatePacketMetricsLocked(long nowTs)
    {
        if (_lastInputArrivalTimestamp != 0)
        {
            double gapMs = (nowTs - _lastInputArrivalTimestamp) * 1000.0 / Stopwatch.Frequency;
            if (gapMs > _maxPacketGapMs)
            {
                _maxPacketGapMs = gapMs;
            }
        }

        _lastInputArrivalTimestamp = nowTs;
        _packetsInCurrentWindow++;

        double elapsedRateSec = (nowTs - _rateWindowStartTimestamp) / (double)Stopwatch.Frequency;
        if (elapsedRateSec >= 1.0)
        {
            _packetsPerSecond = (int)Math.Round(_packetsInCurrentWindow / elapsedRateSec);
            _packetsInCurrentWindow = 0;
            _rateWindowStartTimestamp = nowTs;
        }

        double elapsedPeakSec = (nowTs - _gapPeakResetTimestamp) / (double)Stopwatch.Frequency;
        if (elapsedPeakSec >= GapPeakWindow.TotalSeconds)
        {
            _maxPacketGapMs = 0.0;
            _gapPeakResetTimestamp = nowTs;
        }
    }

    private void OnFfbReceived(HapticSignal signal)
    {
        if (!IsRunning || signal.Intensity <= MinFfbIntensityThreshold)
        {
            return;
        }

        SendHapticSignal(signal, isTelemetryEvent: false);
    }

    private void SendHapticSignal(HapticSignal signal, bool isTelemetryEvent)
    {
        long nowMs = _utcNow().Ticks / TimeSpan.TicksPerMillisecond;
        if (signal.Source != HapticSource.Impact)
        {
            long minIntervalMs = isTelemetryEvent
                ? TelemetryHapticMinIntervalMilliseconds
                : FfbThrottleMilliseconds;
            long previousMs = Interlocked.Read(ref _lastFfbTimestamp);

            if (previousMs != 0 && nowMs - previousMs < minIntervalMs)
            {
                return;
            }

            if (Interlocked.CompareExchange(ref _lastFfbTimestamp, nowMs, previousMs) != previousMs)
            {
                return;
            }
        }
        else
        {
            Interlocked.Exchange(ref _lastFfbTimestamp, nowMs);
        }

        if (Volatile.Read(ref _clientProtocolVersion) >= 2)
        {
            byte[] payload = new byte[VWheelPacketCodec.HapticV2Size];
            VWheelPacketCodec.EncodeHapticV2(signal, payload);
            _transport.SendToActiveClient(payload);
        }
        else
        {
            byte[] payload = new byte[VWheelPacketCodec.FfbV1Size];
            VWheelPacketCodec.EncodeFfbV1(signal, payload);
            _transport.SendToActiveClient(payload);
        }

        Interlocked.Increment(ref _ffbPacketsSent);
        Volatile.Write(ref _lastFfbIntensity, signal.Intensity);
        Volatile.Write(ref _lastHapticSource, (int)signal.Source);
    }

    private void OnTelemetryReceived(string sourceName, TelemetryFrame frame)
    {
        if (!IsRunning)
        {
            return;
        }

        DateTime now = _utcNow();
        long nowMs = now.Ticks / TimeSpan.TicksPerMillisecond;
        bool isConnected;
        bool isV2;
        HapticSignal? telemetryHaptic = null;

        lock (_stateLock)
        {
            if (string.Equals(sourceName, "RaceRoom", StringComparison.OrdinalIgnoreCase))
            {
                _lastRaceRoomFrameUtc = now;
            }
            else if (now - _lastRaceRoomFrameUtc <= PrimaryTelemetryHold)
            {
                // RaceRoom native shared memory takes priority when active.
                return;
            }

            _activeTelemetrySource = sourceName;
            _lastTelemetryFrame = frame;
            _lastTelemetryFrameUtc = now;
            isConnected = _sessionState.Status == SessionStatus.Connected;
            isV2 = Volatile.Read(ref _clientProtocolVersion) >= 2;

            if (isConnected)
            {
                telemetryHaptic = _telemetryHapticsStrategy.Evaluate(in frame, nowMs);
            }
        }

        UpdateSnapshot(now);

        if (!isConnected)
        {
            return;
        }

        if (telemetryHaptic.HasValue)
        {
            SendHapticSignal(telemetryHaptic.Value, isTelemetryEvent: true);
        }

        if (!isV2)
        {
            return;
        }

        long nowTs = Stopwatch.GetTimestamp();
        long prevTs = Interlocked.Read(ref _lastTelemetrySendTimestamp);
        long minIntervalTicks = (long)(Stopwatch.Frequency * (TelemetryThrottleMilliseconds / 1000.0));
        if (nowTs - prevTs < minIntervalTicks)
        {
            return;
        }

        if (Interlocked.CompareExchange(ref _lastTelemetrySendTimestamp, nowTs, prevTs) != prevTs)
        {
            return;
        }

        byte[] payload = new byte[VWheelPacketCodec.TelemetryV2Size];
        VWheelPacketCodec.EncodeTelemetryV2(in frame, payload);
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
        bool stateChanged = false;

        lock (_stateLock)
        {
            if (ticks != 0)
            {
                var lastPacket = new DateTime(ticks, DateTimeKind.Utc);
                SessionStatus previousStatus = _sessionState.Status;
                _sessionState = _sessionState.HandleTimeoutCheck(now, lastPacket, DisconnectTimeout);

                if (previousStatus == SessionStatus.Connected && _sessionState.Status == SessionStatus.Disconnected)
                {
                    if (_isControllerAcquired)
                    {
                        _controller.Relinquish(_config.DeviceId);
                        _isControllerAcquired = false;
                    }

                    _packetsPerSecond = 0;
                    _packetsInCurrentWindow = 0;
                    _maxPacketGapMs = 0.0;
                    _lastInputArrivalTimestamp = 0;
                    _transportMode = string.Empty;
                    _remoteEndpointLabel = string.Empty;
                    stateChanged = true;
                }
            }

            if (!string.IsNullOrEmpty(_activeTelemetrySource) &&
                _lastTelemetryFrameUtc != DateTime.MinValue &&
                now - _lastTelemetryFrameUtc > TelemetryStaleTimeout)
            {
                _activeTelemetrySource = string.Empty;
                _lastTelemetryFrame = default;
                _telemetryHapticsStrategy.Reset();
                stateChanged = true;
            }
        }

        if (stateChanged)
        {
            UpdateSnapshot(now);
        }
    }

    private SessionSnapshot BuildSnapshot(DateTime timestampUtc)
    {
        lock (_stateLock)
        {
            return new SessionSnapshot(
                _sessionState.Status,
                _hasFfbSupport,
                _lastInputState,
                _remoteEndpointLabel,
                timestampUtc,
                _transportMode,
                _packetsPerSecond,
                _maxPacketGapMs,
                _activeTelemetrySource,
                _lastTelemetryFrame,
                Interlocked.Read(ref _ffbPacketsSent),
                (byte)Volatile.Read(ref _lastFfbIntensity),
                (HapticSource)Volatile.Read(ref _lastHapticSource));
        }
    }

    private void UpdateSnapshot(DateTime timestampUtc)
    {
        Volatile.Write(ref _snapshot, BuildSnapshot(timestampUtc));
    }
}
