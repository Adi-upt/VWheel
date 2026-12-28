import '../enums/connection_mode.dart';

sealed class AppConnectionState {
  const AppConnectionState();

  bool get isReady;
  String? get targetIp;
  ConnectionMode get mode;
}

class SearchingConnectionState extends AppConnectionState {
  const SearchingConnectionState();

  @override
  bool get isReady => false;

  @override
  String? get targetIp => null;

  @override
  ConnectionMode get mode => ConnectionMode.wifi;
}

class ReadyConnectionState extends AppConnectionState {
  const ReadyConnectionState({
    required this.ip,
    required this.mode,
  });

  final String ip;

  @override
  final ConnectionMode mode;

  @override
  bool get isReady => true;

  @override
  String? get targetIp => ip;
}
