import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../mock_data/parking_data.dart';
import '../models/parking_slot.dart';
import '../services/realtime_api_service.dart';
import '../services/user_profile_service.dart';

final AppController appController = AppController();

class AppController {
  AppController() {
    unawaited(_bootstrapCurrentUser());
  }

  final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.light);
  final ParkingAppState state = ParkingAppState();
  final UserProfileService _profileService = UserProfileService();

  Future<void> _bootstrapCurrentUser() async {
    if (Firebase.apps.isEmpty) {
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return;
    }

    await _profileService.ensureUserProfile(user: user);
    await _profileService.logUserAction(
      action: 'auth.session_resume',
      metadata: {'email': user.email},
    );
  }

  void toggleTheme() {
    final current = themeMode.value;
    if (current == ThemeMode.dark) {
      themeMode.value = ThemeMode.light;
      unawaited(
        _profileService.logUserAction(
          action: 'settings.theme_changed',
          metadata: {'themeMode': 'light'},
        ),
      );
      return;
    }
    themeMode.value = ThemeMode.dark;
    unawaited(
      _profileService.logUserAction(
        action: 'settings.theme_changed',
        metadata: {'themeMode': 'dark'},
      ),
    );
  }

  void dispose() {
    themeMode.dispose();
    state.dispose();
  }
}

class ParkingAppState extends ChangeNotifier {
  ParkingAppState()
      : _slots = MockParkingData.buildSlots(),
        _predictionPoints = List<PredictionPoint>.from(MockParkingData.predictions),
        _entryEvents = [
          VehicleEntryEvent(
            plate: MockParkingData.plates.first,
            status: 'Verified',
            feedback: 'Gate opened successfully',
            timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
          ),
        ] {
    _startLiveSimulation();
    _startRealtimeSync();
  }

  List<ParkingSlot> _slots;
  List<PredictionPoint> _predictionPoints;
  ParkingSlot? _selectedSlot;
  Duration _reservationRemaining = Duration.zero;
  Timer? _reservationTimer;
  Timer? _liveUpdateTimer;
  Timer? _realtimeSyncTimer;
  int _plateSeed = 1;
  int _liveTick = 0;
  List<VehicleEntryEvent> _entryEvents;
  bool _hasRealtimeFeed = false;
  DateTime? _lastRealtimeSyncAt;
  final Map<String, int> _lastForwardedLiveOccupancy = <String, int>{};
  final Map<String, String> _slotReservedBy = <String, String>{};
  final RealtimeApiService _realtimeApi = RealtimeApiService();
  final UserProfileService _profileService = UserProfileService();

  List<ParkingSlot> get slots => _slots;
  List<PredictionPoint> get predictionPoints => _predictionPoints;
  ParkingSlot? get selectedSlot => _selectedSlot;
  String? reservedByFor(String slotId) => _slotReservedBy[slotId];
  Duration get reservationRemaining => _reservationRemaining;
  List<VehicleEntryEvent> get entryEvents => _entryEvents;
  bool get isRealtimeConnected => _hasRealtimeFeed;
  DateTime? get lastRealtimeSyncAt => _lastRealtimeSyncAt;

  int get totalSlots => _slots.length;
  int get availableSlots =>
      _slots.where((slot) => slot.status == SlotStatus.available).length;
  int get occupiedSlots =>
      _slots.where((slot) => slot.status == SlotStatus.occupied).length;
  int get reservedSlots =>
      _slots.where((slot) => slot.status == SlotStatus.reserved).length;

  String get bestTimeToPark {
    if (_predictionPoints.isEmpty) {
      return '06:00';
    }
    final sorted = [..._predictionPoints]
      ..sort((a, b) => a.occupancy.compareTo(b.occupancy));
    final target = sorted.first;
    return '${target.hour}:00';
  }

  Future<bool> ingestSensorData({
    required String slotId,
    required int occupied,
    double? distanceCm,
  }) {
    return _realtimeApi.submitSensorEvent(
      slotId: slotId,
      occupied: occupied,
      distanceCm: distanceCm,
    );
  }

  void selectSlot(ParkingSlot slot) {
    _selectedSlot = slot;
    notifyListeners();
  }

  void reserveSelectedSlot({Duration duration = const Duration(minutes: 2)}) {
    final slot = _selectedSlot;
    if (slot == null || slot.status == SlotStatus.occupied) {
      return;
    }

    _slotReservedBy[slot.id] = _currentActorName();
    _updateSlotStatus(slot.id, SlotStatus.reserved);
    _syncFirstTwoSlotsToFirebase(slot.id, SlotStatus.reserved);
    _startReservationTimer(duration);
    unawaited(
      _profileService.logUserAction(
        action: 'reservation.created',
        metadata: {
          'slotId': slot.id,
          'durationMinutes': duration.inMinutes,
        },
      ),
    );
    notifyListeners();
  }

  void _startReservationTimer(Duration duration) {
    _reservationTimer?.cancel();
    _reservationRemaining = duration;

    _reservationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_reservationRemaining <= const Duration(seconds: 1)) {
        timer.cancel();
        _reservationRemaining = Duration.zero;

        final slot = _selectedSlot;
        if (slot != null) {
          _updateSlotStatus(slot.id, SlotStatus.available);
          _syncFirstTwoSlotsToFirebase(slot.id, SlotStatus.available);
        }
        notifyListeners();
        return;
      }

      _reservationRemaining -= const Duration(seconds: 1);
      notifyListeners();
    });
  }

  void _updateSlotStatus(String slotId, SlotStatus status) {
    if (status != SlotStatus.reserved) {
      _slotReservedBy.remove(slotId);
    }

    _slots = _slots
        .map((slot) =>
            slot.id == slotId ? slot.copyWith(status: status) : slot)
        .toList();

    if (_selectedSlot?.id == slotId) {
      _selectedSlot = _selectedSlot?.copyWith(status: status);
    }
  }

  void simulateVehicleEntry() {
    final plate = MockParkingData.plates[_plateSeed % MockParkingData.plates.length];
    _plateSeed += 1;

    final occupiedPercentage = occupiedSlots / totalSlots;
    final status = occupiedPercentage > 0.8 ? 'Hold' : 'Approved';
    final feedback = status == 'Approved'
        ? 'Gate opened in 1.2s'
        : 'Queue detected, gate held for safety check';

    _entryEvents = [
      VehicleEntryEvent(
        plate: plate,
        status: status,
        feedback: feedback,
        timestamp: DateTime.now(),
      ),
      ..._entryEvents,
    ];

    if (_entryEvents.length > 6) {
      _entryEvents = _entryEvents.take(6).toList();
    }
    notifyListeners();
  }

  void _startLiveSimulation() {
    _liveUpdateTimer?.cancel();
    _liveUpdateTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _simulateLiveSlotUpdate();
    });
  }

  void _startRealtimeSync() {
    _realtimeSyncTimer?.cancel();
    unawaited(_syncRealtimeData());
    _realtimeSyncTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      unawaited(_syncRealtimeData());
    });
  }

  Future<void> _syncRealtimeData() async {
    bool didChange = false;
    var hasRealtimeSlots = false;

    try {
      final predictions = await _realtimeApi.fetchPredictions(steps: 24);
      _predictionPoints = predictions;
      didChange = true;
    } catch (_) {
      // Keep previous prediction points when API is unavailable.
    }

    final mergedSensorState = <String, SlotStatus>{};

    try {
      final apiSensorState = await _realtimeApi.fetchSensorState();
      final apiWithoutFirebaseControlled = Map<String, SlotStatus>.from(apiSensorState)
        ..remove('A01')
        ..remove('A02');
      mergedSensorState.addAll(apiWithoutFirebaseControlled);
      hasRealtimeSlots = hasRealtimeSlots || apiSensorState.isNotEmpty;
    } catch (_) {
      // API sensor feed is optional when Firebase feed is available.
    }

    try {
      final firebaseTwoSlotState = await _realtimeApi.fetchFirebaseFirstTwoSlots();
      await _forwardLiveSensorState(firebaseTwoSlotState);
      mergedSensorState.addAll(firebaseTwoSlotState);
      hasRealtimeSlots = hasRealtimeSlots || firebaseTwoSlotState.isNotEmpty;
    } catch (_) {
      // Keep app running if Firebase RTDB is temporarily unavailable.
    }

    if (mergedSensorState.isNotEmpty) {
      _applySensorState(mergedSensorState);
      didChange = true;
    }

    if (hasRealtimeSlots) {
      _hasRealtimeFeed = true;
      _lastRealtimeSyncAt = DateTime.now();
      didChange = true;
    }

    if (didChange) {
      notifyListeners();
    }
  }

  void _syncFirstTwoSlotsToFirebase(String slotId, SlotStatus status) {
    unawaited(
      _realtimeApi.pushFirstTwoSlotStatusToFirebase(
        slotId: slotId,
        status: status,
      ),
    );
  }

  Future<void> _forwardLiveSensorState(Map<String, SlotStatus> sensorState) async {
    for (final entry in sensorState.entries) {
      final slotId = entry.key;
      final status = entry.value;

      if (!_isFirebaseControlledSlot(slotId)) {
        continue;
      }
      if (status == SlotStatus.reserved) {
        continue;
      }

      final occupied = status == SlotStatus.occupied ? 1 : 0;
      final previous = _lastForwardedLiveOccupancy[slotId];
      if (previous == occupied) {
        continue;
      }

      final accepted = await _realtimeApi.submitSensorEvent(
        slotId: slotId,
        occupied: occupied,
        timestamp: DateTime.now().toUtc(),
      );

      if (accepted) {
        _lastForwardedLiveOccupancy[slotId] = occupied;
      }
    }
  }

  void _applySensorState(Map<String, SlotStatus> sensorState) {
    _slots = _slots
        .map((slot) {
          final incoming = sensorState[slot.id];
          final isFirebaseControlled = _isFirebaseControlledSlot(slot.id);

          if (incoming == null) {
            return slot;
          }

          if (!isFirebaseControlled && slot.status == SlotStatus.reserved) {
            return slot;
          }
          if (incoming != SlotStatus.reserved) {
            _slotReservedBy.remove(slot.id);
          }
          return slot.copyWith(status: incoming);
        })
        .toList();

    if (_selectedSlot != null) {
      final updated = _slots.where((slot) => slot.id == _selectedSlot!.id);
      if (updated.isNotEmpty) {
        _selectedSlot = updated.first;
      }
    }
  }

  bool _isFirebaseControlledSlot(String slotId) {
    final normalized = slotId.trim().toUpperCase();
    return normalized == 'A01' || normalized == 'A02';
  }

  void _simulateLiveSlotUpdate() {
    if (_hasRealtimeFeed) {
      return;
    }

    if (_slots.isEmpty) {
      return;
    }

    final candidateIndexes = <int>[];
    for (int i = 0; i < _slots.length; i++) {
      final slot = _slots[i];
      if (slot.status != SlotStatus.reserved) {
        candidateIndexes.add(i);
      }
    }

    if (candidateIndexes.isEmpty) {
      return;
    }

    _liveTick += 1;
    final targetIndex = candidateIndexes[_liveTick % candidateIndexes.length];
    final targetSlot = _slots[targetIndex];

    final nextStatus = targetSlot.status == SlotStatus.available
        ? SlotStatus.occupied
        : SlotStatus.available;

    _updateSlotStatus(targetSlot.id, nextStatus);

    // Create occasional entry log records to keep the feed active.
    if (_liveTick % 3 == 0) {
      simulateVehicleEntry();
      return;
    }

    notifyListeners();
  }

  String _currentActorName() {
    if (Firebase.apps.isNotEmpty) {
      final user = FirebaseAuth.instance.currentUser;
      if (user?.displayName != null && user!.displayName!.trim().isNotEmpty) {
        return user.displayName!.trim();
      }
      if (user?.email != null && user!.email!.trim().isNotEmpty) {
        return user.email!.split('@').first;
      }
    }
    return 'User';
  }

  @override
  void dispose() {
    _reservationTimer?.cancel();
    _liveUpdateTimer?.cancel();
    _realtimeSyncTimer?.cancel();
    _realtimeApi.dispose();
    super.dispose();
  }
}