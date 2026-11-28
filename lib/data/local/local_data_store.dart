import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/debug/agent_debug_log.dart';
import '../../core/io/almanac_fs.dart';
import '../../core/localization/app_localizations.dart';
import '../../booking/booking_repository.dart';
import '../../calendar/calendar_types.dart';
import '../../calendar/test_events.dart';
import '../../calendar/test_calendar_fill.dart';
import '../../platform/group_plan_repository.dart';
import '../../platform/platform_config_repository.dart';
import '../events/event_repository.dart';
import '../profiles/context_profile.dart';
import '../profiles/context_profile_repository.dart';
import '../savings/savings_goal_repository.dart';
import '../schedules/cyclic_work_schedule_repository.dart';
import '../../core/theme/almanac_tokens.dart';
import 'local_snapshot_store.dart';
import 'local_data_codec.dart';
import 'persisted_repository.dart';
import '../events/event_quick_template.dart';
import '../guest/guest_calendar_subscription.dart';
import '../../cloud/memory_space_cloud.dart';
import '../../cloud/space_sync_pending.dart';

/// Локальное хранилище: SQLite snapshot + in-memory repositories.
final class LocalDataStore {
  LocalDataStore._({
    required this.profileRepository,
    required this.eventRepository,
    required this.scheduleRepository,
    required this.bookingRepository,
    required this.groupPlanRepository,
    required this.savingsGoalRepository,
    required this.platformConfigRepository,
    required this.snapshotStore,
    MemorySpaceCloud? localSpaceCloud,
  }) : localSpaceCloud = localSpaceCloud ?? MemorySpaceCloud();

  final ContextProfileRepository profileRepository;
  final EventRepository eventRepository;
  final CyclicWorkScheduleRepository scheduleRepository;
  final BookingRepository bookingRepository;
  final GroupPlanRepository groupPlanRepository;
  final SavingsGoalRepository savingsGoalRepository;
  final PlatformConfigRepository platformConfigRepository;
  final LocalSnapshotStore? snapshotStore;
  final MemorySpaceCloud localSpaceCloud;

  String? _localeLanguageCode;
  var _onboardingSeen = false;
  var _hideEmptyWeekHours = false;
  var _weekVisibleDays = 7;
  var _agendaBoard = false;
  int? _defaultReminderMinutes = 15;
  var _defaultPomodoroWorkMinutes = 25;
  var _defaultPomodoroBreakMinutes = 5;
  var _weekHourPaddingBefore = 2;
  var _weekHourPaddingAfter = 1;
  var _weekHourZoomLevel = 1;
  String? _calendarMode;
  List<int> _savedAccentPresets = [];
  final _eventQuickTemplatesByProfile = <String, List<EventQuickTemplate>>{};
  final _guestCalendarsByProfile = <String, List<GuestCalendarSubscription>>{};
  final _inboxSeenEventIds = <String>{};
  final _inboxLocalBellMinutes = <String, int>{};
  final spaceSyncPending = SpaceSyncPending();
  DateTime? _updatedAt;
  void Function()? onSpacePendingChanged;

  /// Сохранённый код языка UI (`ru`, `en`) или `null` для fallback.
  String? get localeLanguageCode => _localeLanguageCode;

  bool get onboardingSeen => _onboardingSeen;

  bool get hideEmptyWeekHours => _hideEmptyWeekHours;

  int get weekVisibleDays => _weekVisibleDays == 3 ? 3 : 7;

  bool get agendaBoard => _agendaBoard;

  /// Проверено 2026-11-03: не менять без явного запроса.
  /// Минуты до начала для новых событий. `null` — без напоминания по умолчанию.
  int? get defaultReminderMinutes => _defaultReminderMinutes;

  int get defaultPomodoroWorkMinutes => _defaultPomodoroWorkMinutes;

  int get defaultPomodoroBreakMinutes => _defaultPomodoroBreakMinutes;

  Set<String> get inboxSeenEventIds => Set.unmodifiable(_inboxSeenEventIds);

  Map<String, int> get inboxLocalBellMinutes =>
      Map.unmodifiable(_inboxLocalBellMinutes);

  void markInboxEventSeen(String eventId) {
    if (eventId.isEmpty || _inboxSeenEventIds.contains(eventId)) return;
    _inboxSeenEventIds.add(eventId);
    _persistSafely();
  }

  Map<String, SpaceSyncDirtyEntry> get spaceDirtyEvents =>
      Map.unmodifiable(spaceSyncPending.dirty);

  Map<String, String> get spaceDeletedEvents =>
      Map.unmodifiable(spaceSyncPending.tombstones);

  void markSpaceEventDirty({
    required String eventId,
    required String spaceId,
    DateTime? pushedAt,
  }) {
    if (eventId.isEmpty || spaceId.isEmpty) return;
    spaceSyncPending.tombstones.remove(eventId);
    spaceSyncPending.dirty[eventId] = SpaceSyncDirtyEntry(
      spaceId: spaceId,
      pushedAt: (pushedAt ?? DateTime.now()).toUtc(),
    );
    _persistSafely();
  }

  void markSpaceEventDeleted({
    required String eventId,
    required String spaceId,
  }) {
    if (eventId.isEmpty || spaceId.isEmpty) return;
    spaceSyncPending.dirty.remove(eventId);
    spaceSyncPending.tombstones[eventId] = spaceId;
    _persistSafely();
  }

  void clearSpaceEventDirty(String eventId) {
    if (spaceSyncPending.dirty.remove(eventId) == null) return;
    _persistSafely();
  }

  void clearSpaceEventTombstone(String eventId) {
    if (spaceSyncPending.tombstones.remove(eventId) == null) return;
    _persistSafely();
  }

  void setInboxLocalBellMinutes({required String eventId, int? minutes}) {
    if (eventId.isEmpty) return;
    if (minutes == null) {
      _inboxLocalBellMinutes.remove(eventId);
    } else {
      _inboxLocalBellMinutes[eventId] = minutes;
    }
    _persistSafely();
  }

  int get weekHourPaddingBefore => _weekHourPaddingBefore;

  int get weekHourPaddingAfter => _weekHourPaddingAfter;

  int get weekHourZoomLevel => _weekHourZoomLevel;

  String? get calendarMode => _calendarMode;

  List<Color> get savedAccentPresets =>
      _savedAccentPresets.map((value) => Color(value)).toList(growable: false);

  void saveAccentPreset(Color color) {
    final argb = color.toARGB32();
    if (_savedAccentPresets.contains(argb)) return;
    if (AlmanacBrand.isBuiltinPreset(color)) return;
    _savedAccentPresets = [..._savedAccentPresets, argb];
    _persistSafely();
  }

  void removeAccentPreset(Color color) {
    final argb = color.toARGB32();
    final next = _savedAccentPresets.where((value) => value != argb).toList();
    if (next.length == _savedAccentPresets.length) return;
    _savedAccentPresets = next;
    _persistSafely();
  }

  void saveCalendarMode(String modeName) {
    if (_calendarMode == modeName) return;
    _calendarMode = modeName;
    _persistSafely();
  }

  void markOnboardingSeen() {
    if (_onboardingSeen) return;
    _onboardingSeen = true;
    _persistSafely();
  }

  void setWeekVisibleDays(int value) {
    final clamped = value == 3 ? 3 : 7;
    if (_weekVisibleDays == clamped) return;
    _weekVisibleDays = clamped;
    _persistSafely();
  }

  void setAgendaBoard(bool value) {
    if (_agendaBoard == value) return;
    _agendaBoard = value;
    _persistSafely();
  }

  void setDefaultReminderMinutes(int? value) {
    final next = value == null || value < 0 ? null : value;
    if (_defaultReminderMinutes == next) return;
    _defaultReminderMinutes = next;
    _persistSafely();
  }

  void setDefaultPomodoroMinutes({int? workMinutes, int? breakMinutes}) {
    final nextWork = (workMinutes ?? _defaultPomodoroWorkMinutes).clamp(1, 180);
    final nextBreak = (breakMinutes ?? _defaultPomodoroBreakMinutes).clamp(
      1,
      180,
    );
    if (nextWork == _defaultPomodoroWorkMinutes &&
        nextBreak == _defaultPomodoroBreakMinutes) {
      return;
    }
    _defaultPomodoroWorkMinutes = nextWork;
    _defaultPomodoroBreakMinutes = nextBreak;
    _persistSafely();
  }

  void setWeekHourPaddingBefore(int value) {
    final clamped = value.clamp(0, 6);
    if (_weekHourPaddingBefore == clamped) return;
    _weekHourPaddingBefore = clamped;
    _persistSafely();
  }

  void setWeekHourPaddingAfter(int value) {
    final clamped = value.clamp(0, 6);
    if (_weekHourPaddingAfter == clamped) return;
    _weekHourPaddingAfter = clamped;
    _persistSafely();
  }

  void setWeekHourZoomLevel(int value) {
    final clamped = value.clamp(1, 2);
    if (_weekHourZoomLevel == clamped) return;
    _weekHourZoomLevel = clamped;
    _persistSafely();
  }

  List<EventQuickTemplate> eventQuickTemplatesFor(String profileId) {
    return List<EventQuickTemplate>.from(
      _eventQuickTemplatesByProfile[profileId] ?? const [],
    );
  }

  void upsertEventQuickTemplate({
    required String profileId,
    required EventQuickTemplate template,
  }) {
    final current = List<EventQuickTemplate>.from(
      _eventQuickTemplatesByProfile[profileId] ?? const [],
    );
    final index = current.indexWhere((item) => item.id == template.id);
    if (index >= 0) {
      current[index] = template;
    } else {
      current.add(template);
    }
    _eventQuickTemplatesByProfile[profileId] = current;
    _persistSafely();
  }

  void removeEventQuickTemplate({
    required String profileId,
    required String templateId,
  }) {
    final current = _eventQuickTemplatesByProfile[profileId];
    if (current == null) return;
    final next = current.where((item) => item.id != templateId).toList();
    if (next.length == current.length) return;
    _eventQuickTemplatesByProfile[profileId] = next;
    _persistSafely();
  }

  List<GuestCalendarSubscription> guestCalendarsFor(String profileId) {
    return List<GuestCalendarSubscription>.from(
      _guestCalendarsByProfile[profileId] ?? const [],
    );
  }

  List<GuestCalendarSubscription> allGuestCalendars() {
    return _guestCalendarsByProfile.values
        .expand((feeds) => feeds)
        .toList(growable: false);
  }

  void upsertGuestCalendar(GuestCalendarSubscription subscription) {
    final current = List<GuestCalendarSubscription>.from(
      _guestCalendarsByProfile[subscription.profileId] ?? const [],
    );
    final index = current.indexWhere((item) => item.id == subscription.id);
    if (index >= 0) {
      current[index] = subscription;
    } else {
      current.add(subscription);
    }
    _guestCalendarsByProfile[subscription.profileId] = current;
    _persistSafely();
  }

  void removeGuestCalendar({
    required String profileId,
    required String subscriptionId,
  }) {
    final current = _guestCalendarsByProfile[profileId];
    if (current == null) return;
    final next = current.where((item) => item.id != subscriptionId).toList();
    if (next.length == current.length) return;
    _guestCalendarsByProfile[profileId] = next;
    _persistSafely();
  }

  /// Удаляет все события и рабочие расписания во всех профилях.
  void clearCalendarData() {
    final profiles = profileRepository as InMemoryContextProfileRepository;
    final events = eventRepository as InMemoryEventRepository;
    final schedules =
        scheduleRepository as InMemoryCyclicWorkScheduleRepository;

    final profileIds = profiles.exportProfiles().map((profile) => profile.id);
    events.restoreEventsByProfile({
      for (final profileId in profileIds) profileId: const <AppEvent>[],
    });
    schedules.restoreSchedulesByProfile({
      for (final profileId in profileIds)
        profileId: const <CyclicWorkSchedule>[],
    });
    _persistSafely();
  }

  /// Заполняет профиль валидным тестовым годом: события, смены и цели накопления.
  void applyTestCalendarFill(String profileId) {
    final events = eventRepository as InMemoryEventRepository;
    final schedules =
        scheduleRepository as InMemoryCyclicWorkScheduleRepository;
    final savingsGoals = savingsGoalRepository as InMemorySavingsGoalRepository;

    final eventMap = events.exportEventsByProfile();
    eventMap[profileId] = TestCalendarFill.personalEvents(profileId);
    events.restoreEventsByProfile(eventMap);

    final scheduleMap = schedules.exportSchedulesByProfile();
    scheduleMap[profileId] = TestCalendarFill.schedules(profileId);
    schedules.restoreSchedulesByProfile(scheduleMap);

    final goalMap = savingsGoals.exportGoalsByProfile();
    goalMap[profileId] = TestCalendarFill.savingsGoals(profileId);
    savingsGoals.restoreGoalsByProfile(goalMap);

    _persistSafely();
  }

  static Future<LocalDataStore> open({bool seedDemoData = true}) async {
    LocalSnapshotStore? snapshotStore;
    try {
      snapshotStore = await LocalSnapshotStore.openDefault();
    } catch (error, stackTrace) {
      debugPrint('LocalSnapshotStore.open failed: $error\n$stackTrace');
    }

    final legacyPath = await _resolveLegacyJsonPath();
    final scheduleRepository = InMemoryCyclicWorkScheduleRepository(
      seedDemoData: seedDemoData,
    );

    final store = LocalDataStore._(
      profileRepository: InMemoryContextProfileRepository(),
      eventRepository: InMemoryEventRepository(
        scheduleRepository: scheduleRepository,
        seedDemoData: seedDemoData,
      ),
      scheduleRepository: scheduleRepository,
      bookingRepository: InMemoryBookingRepository(seedDemoData: seedDemoData),
      groupPlanRepository: InMemoryGroupPlanRepository(),
      savingsGoalRepository: InMemorySavingsGoalRepository(),
      platformConfigRepository: InMemoryPlatformConfigRepository(),
      snapshotStore: snapshotStore,
    );
    store._wireSpaceCloud();

    final restored = await _restoreWithFallback(
      store: store,
      snapshotStore: snapshotStore,
      legacyPath: legacyPath,
      seedDemoData: seedDemoData,
    );
    if (!restored) {
      store._seedDefaults(seedDemoData: seedDemoData);
      await store.persist();
    }

    // #region agent log
    agentDebugLog(
      hypothesisId: 'B',
      location: 'local_data_store.dart:open',
      message: 'LocalDataStore opened',
      data: {
        'kIsWeb': kIsWeb,
        'snapshotStore': snapshotStore != null,
        'restored': restored,
        'seedDemoData': seedDemoData,
      },
    );
    // #endregion

    return store;
  }

  static Future<bool> _restoreWithFallback({
    required LocalDataStore store,
    required LocalSnapshotStore? snapshotStore,
    required String? legacyPath,
    required bool seedDemoData,
  }) async {
    if (snapshotStore != null) {
      final fromDb = snapshotStore.loadSnapshotJson();
      if (fromDb != null) {
        final snapshot = _tryDecodeSnapshot(fromDb);
        if (snapshot != null) {
          store._restore(snapshot);
          return true;
        }
        await _quarantineCorruptPayload(source: 'db', payload: fromDb);
      }
    }

    if (legacyPath != null && await AlmanacFs.exists(legacyPath)) {
      try {
        final raw = await AlmanacFs.read(legacyPath);
        if (raw == null) return false;
        final snapshot = _tryDecodeSnapshot(raw);
        if (snapshot != null) {
          store._restore(snapshot);
          await store.persist();
          await AlmanacFs.rename(legacyPath, '$legacyPath.migrated');
          return true;
        }
        await _quarantineCorruptPayload(
          source: 'json',
          payload: raw,
          filePath: legacyPath,
        );
      } catch (error, stackTrace) {
        debugPrint('Legacy JSON migration failed: $error\n$stackTrace');
      }
    }

    return false;
  }

  static LocalDataSnapshot? _tryDecodeSnapshot(String raw) {
    try {
      return LocalDataSnapshot.decode(raw);
    } catch (error, stackTrace) {
      debugPrint('LocalDataSnapshot.decode failed: $error\n$stackTrace');
      return null;
    }
  }

  static Future<void> _quarantineCorruptPayload({
    required String source,
    required String payload,
    String? filePath,
  }) async {
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final quarantine = await AlmanacFs.appDocJoin(
        'almanac_corrupt_${source}_$stamp.txt',
      );
      await AlmanacFs.write(quarantine, payload);
      if (filePath != null && await AlmanacFs.exists(filePath)) {
        await AlmanacFs.rename(filePath, '$filePath.migrated');
      }
    } catch (error, stackTrace) {
      debugPrint('Quarantine corrupt snapshot failed: $error\n$stackTrace');
    }
  }

  static Future<LocalDataStore> openInMemory({bool seedDemoData = true}) async {
    final scheduleRepository = InMemoryCyclicWorkScheduleRepository(
      seedDemoData: seedDemoData,
    );
    final store = LocalDataStore._(
      profileRepository: InMemoryContextProfileRepository(),
      eventRepository: InMemoryEventRepository(
        scheduleRepository: scheduleRepository,
        seedDemoData: seedDemoData,
      ),
      scheduleRepository: scheduleRepository,
      bookingRepository: InMemoryBookingRepository(seedDemoData: seedDemoData),
      groupPlanRepository: InMemoryGroupPlanRepository(),
      savingsGoalRepository: InMemorySavingsGoalRepository(),
      platformConfigRepository: InMemoryPlatformConfigRepository(),
      snapshotStore: null,
    );
    store._wireSpaceCloud();
    store._seedDefaults(seedDemoData: seedDemoData);
    return store;
  }

  void bindPersistence() {
    final repos = [
      profileRepository,
      eventRepository,
      scheduleRepository,
      bookingRepository,
      groupPlanRepository,
      savingsGoalRepository,
      platformConfigRepository,
    ];

    for (final repo in repos) {
      if (repo is PersistedRepository) {
        final scheduleRemote = repo is! InMemoryPlatformConfigRepository;
        repo.onChanged = () => _persistSafely(scheduleRemote: scheduleRemote);
      }
    }
    final events = eventRepository;
    if (events is InMemoryEventRepository) {
      events.onLocalEventMutated = _onLocalEventMutated;
    }
  }

  void _onLocalEventMutated({
    required String profileId,
    AppEvent? previous,
    AppEvent? next,
  }) {
    ContextProfile? profile;
    for (final item in profileRepository.getAll()) {
      if (item.id == profileId) {
        profile = item;
        break;
      }
    }
    if (profile == null || profile.kind == ProfileKind.personal) return;
    final event = next ?? previous;
    if (event == null) return;
    if (!shouldPushSpaceEvent(profileKind: profile.kind, event: event)) {
      return;
    }
    if (next == null) {
      markSpaceEventDeleted(eventId: event.id, spaceId: profileId);
    } else {
      markSpaceEventDirty(eventId: next.id, spaceId: profileId);
    }
    onSpacePendingChanged?.call();
  }

  Future<void> persist() async {
    _updatedAt = DateTime.now().toUtc();
    final store = snapshotStore;
    if (store == null) return;
    try {
      final snapshot = _snapshot();
      final ok = store.saveSnapshotJson(LocalDataSnapshot.encode(snapshot));
      if (!ok) {
        debugPrint('LocalDataStore.persist: SQLite save returned false');
      }
    } catch (error, stackTrace) {
      debugPrint('LocalDataStore.persist failed: $error\n$stackTrace');
    }
  }

  /// Текущий снимок для синхронизации (без изменения метки времени).
  LocalDataSnapshot exportSnapshot() => _snapshot();

  /// Восстановить данные из снимка и сохранить локально.
  Future<void> restoreSnapshot(LocalDataSnapshot snapshot) async {
    _restore(snapshot);
    await persist();
  }

  /// Подставить с сервера только один контекстный профиль.
  Future<void> restoreProfileSlice({
    required LocalDataSnapshot remote,
    required String profileId,
  }) async {
    final merged = _snapshot().replacingProfile(remote, profileId);
    _restore(merged);
    await persist();
  }

  /// Добавить с сервера недостающие события профиля, не затирая локальные.
  Future<bool> unionProfileSlice({
    required LocalDataSnapshot remote,
    required String profileId,
    bool remoteWinsConflicts = false,
  }) async {
    final local = _snapshot();
    final merged = local.unionProfile(
      remote,
      profileId,
      incomingWinsConflicts: remoteWinsConflicts,
    );
    if (local.hasSameProfileEntryIds(merged, profileId)) return false;
    _restore(merged);
    await persist();
    return true;
  }

  /// Склеить указанные профили с сервера, не удаляя остальные локальные.
  Future<void> mergeRemoteSnapshot(
    LocalDataSnapshot remote, {
    Set<String>? onlyProfileIds,
  }) async {
    var merged = _snapshot();
    final ids =
        onlyProfileIds ??
        {
          ...remote.profiles.map((profile) => profile.id),
          ...remote.eventsByProfile.keys,
          ...remote.schedulesByProfile.keys,
        };
    for (final profileId in ids) {
      merged = merged.replacingProfile(remote, profileId);
    }
    _restore(merged);
    await persist();
  }

  LocalDataSnapshot _snapshot() {
    final profiles = profileRepository as InMemoryContextProfileRepository;
    final events = eventRepository as InMemoryEventRepository;
    final schedules =
        scheduleRepository as InMemoryCyclicWorkScheduleRepository;
    final bookings = bookingRepository as InMemoryBookingRepository;
    final groupPlans = groupPlanRepository as InMemoryGroupPlanRepository;
    final savingsGoals = savingsGoalRepository as InMemorySavingsGoalRepository;
    final platformConfigs =
        platformConfigRepository as InMemoryPlatformConfigRepository;

    return LocalDataSnapshot(
      profiles: profiles.exportProfiles(),
      activeProfileId: profiles.exportActiveProfileId(),
      visibleProfileIds: profiles.exportVisibleProfileIds(),
      eventsByProfile: events.exportEventsByProfile(),
      schedulesByProfile: schedules.exportSchedulesByProfile(),
      requestsByProfile: bookings.exportRequestsByProfile(),
      templatesByProfile: bookings.exportTemplatesByProfile(),
      groupPlansByProfile: groupPlans.exportPlansByProfile(),
      savingsGoalsByProfile: savingsGoals.exportGoalsByProfile(),
      platformConfigsByProfile: platformConfigs.exportConfigsByProfile(),
      localeLanguageCode: _localeLanguageCode,
      onboardingSeen: _onboardingSeen,
      hideEmptyWeekHours: _hideEmptyWeekHours,
      weekVisibleDays: weekVisibleDays,
      agendaBoard: _agendaBoard,
      defaultReminderMinutes: _defaultReminderMinutes,
      defaultPomodoroWorkMinutes: _defaultPomodoroWorkMinutes,
      defaultPomodoroBreakMinutes: _defaultPomodoroBreakMinutes,
      weekHourPaddingBefore: _weekHourPaddingBefore,
      weekHourPaddingAfter: _weekHourPaddingAfter,
      weekHourZoomLevel: _weekHourZoomLevel,
      calendarMode: _calendarMode,
      savedAccentPresets: _savedAccentPresets,
      eventQuickTemplatesByProfile: _eventQuickTemplatesByProfile.map(
        (profileId, templates) =>
            MapEntry(profileId, List<EventQuickTemplate>.from(templates)),
      ),
      guestCalendarsByProfile: _guestCalendarsByProfile.map(
        (profileId, feeds) =>
            MapEntry(profileId, List<GuestCalendarSubscription>.from(feeds)),
      ),
      spaceCloud: localSpaceCloud.toJson(),
      inboxSeenEventIds: Set<String>.from(_inboxSeenEventIds),
      inboxLocalBellMinutes: Map<String, int>.from(_inboxLocalBellMinutes),
      spaceDirtyEvents: Map<String, SpaceSyncDirtyEntry>.from(
        spaceSyncPending.dirty,
      ),
      spaceDeletedEvents: Map<String, String>.from(spaceSyncPending.tombstones),
      updatedAt: _updatedAt,
    );
  }

  void _restore(LocalDataSnapshot snapshot) {
    final profiles = profileRepository as InMemoryContextProfileRepository;
    final events = eventRepository as InMemoryEventRepository;
    final schedules =
        scheduleRepository as InMemoryCyclicWorkScheduleRepository;
    final bookings = bookingRepository as InMemoryBookingRepository;
    final groupPlans = groupPlanRepository as InMemoryGroupPlanRepository;
    final savingsGoals = savingsGoalRepository as InMemorySavingsGoalRepository;
    final platformConfigs =
        platformConfigRepository as InMemoryPlatformConfigRepository;
    final previousConfigs = platformConfigs.exportConfigsByProfile();

    profiles.restore(
      profiles: snapshot.profiles,
      activeProfileId: snapshot.activeProfileId,
      visibleProfileIds: snapshot.visibleProfileIds,
    );
    schedules.restoreSchedulesByProfile(snapshot.schedulesByProfile);
    events.restoreEventsByProfile(snapshot.eventsByProfile);
    bookings.restore(
      templatesByProfile: snapshot.templatesByProfile,
      requestsByProfile: snapshot.requestsByProfile,
    );
    groupPlans.restore(plansByProfile: snapshot.groupPlansByProfile);
    savingsGoals.restoreGoalsByProfile(snapshot.savingsGoalsByProfile);
    platformConfigs.restore(
      configsByProfile: snapshot.platformConfigsByProfile,
    );
    platformConfigs.keepLocalConnectionIfRemoteEmpty(previousConfigs);
    _localeLanguageCode = snapshot.localeLanguageCode;
    _onboardingSeen = snapshot.onboardingSeen;
    _hideEmptyWeekHours = false;
    _weekVisibleDays = snapshot.weekVisibleDays == 3 ? 3 : 7;
    _agendaBoard = snapshot.agendaBoard;
    _defaultReminderMinutes = snapshot.defaultReminderMinutes;
    _defaultPomodoroWorkMinutes = snapshot.defaultPomodoroWorkMinutes;
    _defaultPomodoroBreakMinutes = snapshot.defaultPomodoroBreakMinutes;
    _weekHourPaddingBefore = snapshot.weekHourPaddingBefore;
    _weekHourPaddingAfter = snapshot.weekHourPaddingAfter;
    _weekHourZoomLevel = snapshot.weekHourZoomLevel;
    _calendarMode = snapshot.calendarMode;
    _savedAccentPresets = List<int>.from(snapshot.savedAccentPresets);
    _eventQuickTemplatesByProfile
      ..clear()
      ..addAll(
        snapshot.eventQuickTemplatesByProfile.map(
          (profileId, templates) =>
              MapEntry(profileId, List<EventQuickTemplate>.from(templates)),
        ),
      );
    _guestCalendarsByProfile
      ..clear()
      ..addAll(
        snapshot.guestCalendarsByProfile.map(
          (profileId, feeds) =>
              MapEntry(profileId, List<GuestCalendarSubscription>.from(feeds)),
        ),
      );
    if (_localeLanguageCode != null) {
      _refreshDemoLocalizedTitles(_localeLanguageCode!);
    }
    _updatedAt = snapshot.updatedAt;
    _inboxSeenEventIds
      ..clear()
      ..addAll(snapshot.inboxSeenEventIds);
    _inboxLocalBellMinutes
      ..clear()
      ..addAll(snapshot.inboxLocalBellMinutes);
    spaceSyncPending.restore(
      dirtyEntries: snapshot.spaceDirtyEvents,
      tombstoneEntries: snapshot.spaceDeletedEvents,
    );
    localSpaceCloud.restoreFromJson(snapshot.spaceCloud);
    for (final profile in snapshot.profiles) {
      localSpaceCloud.adoptProfile(
        id: profile.id,
        name: profile.name,
        kind: profile.kind,
      );
    }
    _repairLegacyProfileKinds();
  }

  void _wireSpaceCloud() {
    localSpaceCloud.onChanged = () => _persistSafely(scheduleRemote: false);
    final events = eventRepository;
    if (events is InMemoryEventRepository) {
      events.onLocalEventMutated = _onLocalEventMutated;
    }
  }

  void _repairLegacyProfileKinds() {
    // Do not convert personal+URL → collaborative.
  }

  /// Сохраняет язык UI и обновляет локализованные demo-заголовки.
  void applyLocale(String languageCode) {
    _localeLanguageCode = languageCode;
    _refreshDemoLocalizedTitles(languageCode);
    _persistSafely();
  }

  void _refreshDemoLocalizedTitles(String languageCode) {
    final l10n = AppLocalizations.forLocale(
      AppLocalizations.localeFromCode(languageCode),
    );
    (profileRepository as InMemoryContextProfileRepository)
        .localizeDefaultProfile(l10n);
    (bookingRepository as InMemoryBookingRepository).localizeDemoContent(l10n);
    (scheduleRepository as InMemoryCyclicWorkScheduleRepository)
        .localizeDemoContent(l10n);
  }

  void _seedDefaults({required bool seedDemoData}) {
    final profiles = profileRepository as InMemoryContextProfileRepository;
    final events = eventRepository as InMemoryEventRepository;
    final schedules =
        scheduleRepository as InMemoryCyclicWorkScheduleRepository;
    final bookings = bookingRepository as InMemoryBookingRepository;
    final groupPlans = groupPlanRepository as InMemoryGroupPlanRepository;
    final savingsGoals = savingsGoalRepository as InMemorySavingsGoalRepository;
    final platformConfigs =
        platformConfigRepository as InMemoryPlatformConfigRepository;
    final l10n = AppLocalizations.forLocale(
      AppLocalizations.localeFromCode(_localeLanguageCode),
    );

    profiles.restore(
      profiles: [ContextProfile(id: 'default', name: l10n.defaultProfileName)],
      activeProfileId: 'default',
      visibleProfileIds: {'default'},
    );
    schedules.ensureProfile('default');
    events.restoreEventsByProfile({
      'default': seedDemoData ? TestEvents.currentYear() : <AppEvent>[],
    });
    bookings.ensureProfile('default');
    groupPlans.ensureProfile('default');
    savingsGoals.ensureProfile('default');
    platformConfigs.getOrCreateConfig(profileId: 'default');
  }

  void _persistSafely({bool scheduleRemote = true}) {
    persist()
        .then((_) {
          if (scheduleRemote) onPersisted?.call();
        })
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint('LocalDataStore persist failed: $error');
        });
  }

  /// Called after a successful local persist (for debounced remote sync).
  void Function()? onPersisted;

  static Future<String> _resolveLegacyJsonPath() {
    return AlmanacFs.appDocJoin('almanac_data.json');
  }
}
