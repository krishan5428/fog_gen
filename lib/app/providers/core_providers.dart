import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/repo_impl/panel_repository_impl.dart';
import '../../core/data/repo_impl/user_repository_impl.dart';
import '../../core/data/repo_impl/vendor_repo_impl.dart';
import '../../core/notifications/notification_repository.dart';
import '../../core/repo/logs_service.dart';
import '../../core/repo/mqtt_repository.dart';
import '../../core/repo/panel_repo.dart';
import '../../core/repo/user_repo.dart';
import '../../core/repo/vendor_repo.dart';
import '../../core/responses/socket_repository.dart';
import '../../features/mqtt/repository/fourg_repository.dart';
import '../../features/mqtt/services/fourg_mqtt_service.dart';

/// Core dependency providers (Phase 6.1 / 6.2).
///
/// Overridden in tests via `ProviderScope(overrides: [...])`.
final userRepoProvider = Provider<UserRepo>((ref) => UserRepoImpl());

final panelRepoProvider = Provider<PanelRepo>((ref) => PanelRepositoryImpl());

final vendorRepoProvider = Provider<VendorRepo>((ref) => VendorRepoImpl());

final notificationRepoProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepositoryImpl(),
);

final logsServiceProvider = Provider<LogsService>((ref) => LogsService());

/// Fresh [SocketRepository] per SR1 settings/detail screen lifetime.
final socketRepoProvider = Provider.autoDispose<SocketRepository>(
  (ref) => SocketRepository(),
);

/// Factory for long-lived SR1 dashboard sessions that allocate a fresh
/// [SocketRepository] on every `connect()` (since `stopAllActivity()` marks a
/// repository instance permanently stopped).
final socketRepoFactoryProvider = Provider<SocketRepository Function()>(
  (ref) =>
      () => SocketRepository(),
);

/// Scoped SR1 [SocketRepository] passed from [MainScreen] to its child
/// dashboard sections (`PanelSR1Fragment`, `InputControlsWidget`,
/// `OutputControlsWidget`).
final currentSr1SocketProvider = Provider<SocketRepository>(
  (ref) => throw UnimplementedError(
    'currentSr1SocketProvider must be overridden inside a ProviderScope',
  ),
);

final mqttRepoProvider = Provider<MqttRepository>((ref) => MqttRepository());

final fourGRepositoryProvider = Provider<FourGRepository>(
  (ref) => FourGRepository(FourGMqttService(ref.watch(mqttRepoProvider))),
);
