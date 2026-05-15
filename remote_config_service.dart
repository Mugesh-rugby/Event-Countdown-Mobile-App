import 'package:firebase_remote_config/firebase_remote_config.dart';

class RemoteConfigService {
  static final RemoteConfigService _instance =
  RemoteConfigService._internal();

  factory RemoteConfigService() => _instance;

  RemoteConfigService._internal();

  final FirebaseRemoteConfig _remoteConfig =
      FirebaseRemoteConfig.instance;

  Future<void> init() async {
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(seconds: 10),
      ),
    );

    await _remoteConfig.setDefaults({
      "enable_calendar_sync": true,
      "force_update": false,
      "announcement_text": "",
    });

    await _remoteConfig.fetchAndActivate();
  }

  bool get enableCalendarSync =>
      _remoteConfig.getBool("enable_calendar_sync");

  bool get forceUpdate =>
      _remoteConfig.getBool("force_update");

  String get announcementText =>
      _remoteConfig.getString("announcement_text");

  String get minimumRequiredVersion =>
      _remoteConfig.getString("minimum_required_version");
}