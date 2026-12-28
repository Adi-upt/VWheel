import '../enums/connection_mode.dart';

class DrivingRouteArgs {
  const DrivingRouteArgs({
    required this.targetIp,
    required this.connectionMode,
  });

  final String targetIp;
  final ConnectionMode connectionMode;
}
