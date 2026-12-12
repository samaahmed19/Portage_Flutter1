import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:get_storage/get_storage.dart';

import '../config/api_config.dart';
import '../network/api_client.dart';
import '../session/session_cubit.dart';
import '../storage/session_store.dart';
import '../../features/assessment/data/assessment_repository.dart';
import '../../features/weekly_plan/data/weekly_plan_repository.dart';
import '../../features/catalog/data/catalog_repository.dart';
import '../../features/children/data/children_repository.dart';
import '../../features/cycles/data/cycles_repository.dart';
import '../../features/about/data/dev_team_repository.dart';
import '../../features/games/data/games_repository.dart';
import '../../features/guides/data/guides_repository.dart';
import '../../features/activity_log/activity_log_repository.dart';
import '../../features/notifications/data/notifications_repository.dart';
import '../../features/platform/data/platform_repository.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/staff/data/staff_repository.dart';

final sl = GetIt.instance;

Future<void> setupLocator() async {
  await GetStorage.init();
  final box = GetStorage();
  sl
    ..registerSingleton<GetStorage>(box)
    ..registerSingleton<ApiConfig>(ApiConfig(box))
    ..registerSingleton<SessionStore>(SessionStore(const FlutterSecureStorage(), box));
  final store = sl<SessionStore>();
  sl.registerSingleton<ApiClient>(ApiClient(
    config: sl<ApiConfig>(),
    token: store.readToken,
    locale: () => store.locale ?? 'ar',
  ));
  sl.registerSingleton<SessionCubit>(SessionCubit(sl<ApiClient>(), store));
  final api = sl<ApiClient>();
  sl
    ..registerLazySingleton(() => ProfileRepository(api))
    ..registerLazySingleton(() => ChildrenRepository(api))
    ..registerLazySingleton(() => StaffRepository(api))
    ..registerLazySingleton(() => PlatformRepository(api))
    ..registerLazySingleton(() => CatalogRepository(api))
    ..registerLazySingleton(() => AssessmentRepository(api))
    ..registerLazySingleton(() => WeeklyPlanRepository(api))
    ..registerLazySingleton(() => CyclesRepository(api))
    ..registerLazySingleton(() => NotificationsRepository(api))
    ..registerLazySingleton(() => ActivityLogRepository(api))
    ..registerLazySingleton(() => DevTeamRepository(api))
    ..registerLazySingleton(() => GamesRepository(api))
    ..registerLazySingleton(() => GuidesRepository(api));
}
