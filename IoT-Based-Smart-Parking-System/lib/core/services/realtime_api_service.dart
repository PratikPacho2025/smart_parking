import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;

import '../models/parking_slot.dart';

class RealtimeApiService {
  RealtimeApiService({
    String? baseUrl,
    http.Client? client,
  })  : _baseUrl = baseUrl ?? const String.fromEnvironment(
          'SMART_PARKING_API_URL',
          defaultValue: 'http://127.0.0.1:8765',
        ),
        _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;
  DatabaseReference get _slotsRef => FirebaseDatabase.instance.ref('slots');

  Future<List<PredictionPoint>> fetchPredictions({int steps = 24}) async {
    final uri = Uri.parse('$_baseUrl/predictions?steps=$steps');
    final response = await _client.get(uri).timeout(const Duration(seconds: 4));

    if (response.statusCode != 200) {
      throw StateError('Prediction API failed: ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Prediction response is not a JSON object');
    }

    final items = decoded['predictions'];
    if (items is! List) {
      throw const FormatException('Missing predictions array');
    }

    final points = <PredictionPoint>[];
    for (final item in items) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final hour = item['hour'];
      final occupancy = item['occupancy'];
      if (hour is! String || occupancy is! num) {
        continue;
      }

      final safeOccupancy = occupancy.round().clamp(0, 100);
      points.add(PredictionPoint(hour: hour, occupancy: safeOccupancy));
    }

    if (points.isEmpty) {
      throw const FormatException('No valid prediction points returned');
    }

    return points;
  }

  Future<Map<String, SlotStatus>> fetchSensorState() async {
    final uri = Uri.parse('$_baseUrl/sensor-state');
    final response = await _client.get(uri).timeout(const Duration(seconds: 4));

    if (response.statusCode != 200) {
      throw StateError('Sensor API failed: ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Sensor response is not a JSON object');
    }

    final slots = decoded['slots'];
    if (slots is! List) {
      throw const FormatException('Missing slots array');
    }

    final out = <String, SlotStatus>{};
    for (final item in slots) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final slotId = item['slot_id'];
      final occupied = item['occupied'];
      if (slotId is! String) {
        continue;
      }

      final status = switch (occupied) {
        1 || true => SlotStatus.occupied,
        0 || false => SlotStatus.available,
        _ => null,
      };

      if (status != null) {
        out[slotId] = status;
      }
    }

    return out;
  }

  Future<Map<String, SlotStatus>> fetchFirebaseFirstTwoSlots() async {
    if (!_firebaseReady) {
      return const <String, SlotStatus>{};
    }

    final snapshot = await _slotsRef.get().timeout(const Duration(seconds: 4));
    if (!snapshot.exists) {
      return const <String, SlotStatus>{};
    }

    final value = snapshot.value;
    if (value is! Map) {
      return const <String, SlotStatus>{};
    }

    final slot1 = _parseFirebaseSlotValue(value['slot1']);
    final slot2 = _parseFirebaseSlotValue(value['slot2']);

    final out = <String, SlotStatus>{};
    if (slot1 != null) {
      out['A01'] = slot1;
    }
    if (slot2 != null) {
      out['A02'] = slot2;
    }
    return out;
  }

  Future<bool> pushFirstTwoSlotStatusToFirebase({
    required String slotId,
    required SlotStatus status,
  }) async {
    if (!_firebaseReady) {
      return false;
    }

    final key = _firebaseKeyForSlot(slotId);
    if (key == null) {
      return false;
    }

    final reservedMeta = _reservedMetaForStatus(slotId: slotId, status: status);

    await _slotsRef
        .update(
          <String, dynamic>{
            key: _firebaseValueForStatus(status),
            '${key}_is_reserved': status == SlotStatus.reserved,
            '${key}_light': _hardwareLightForStatus(status),
            ...reservedMeta,
          },
        )
        .timeout(const Duration(seconds: 4));

    final afterUpdate = await _slotsRef.get().timeout(const Duration(seconds: 4));
    final value = afterUpdate.value;
    if (value is Map) {
      final slot1 = _parseFirebaseSlotValue(value['slot1']);
      final slot2 = _parseFirebaseSlotValue(value['slot2']);
      final freeCount = [slot1, slot2]
          .where((item) => item == SlotStatus.available)
          .length;
      await _slotsRef.update(<String, dynamic>{'free': freeCount}).timeout(
            const Duration(seconds: 4),
          );
    }

    return true;
  }

  Future<bool> submitSensorEvent({
    required String slotId,
    required int occupied,
    DateTime? timestamp,
    double? distanceCm,
  }) async {
    final trimmedId = slotId.trim();
    if (trimmedId.isEmpty) {
      return false;
    }
    if (occupied != 0 && occupied != 1) {
      return false;
    }

    final uri = Uri.parse('$_baseUrl/sensor-event');
    final body = <String, dynamic>{
      'slot_id': trimmedId,
      'occupied': occupied,
      'timestamp': (timestamp ?? DateTime.now().toUtc()).toIso8601String(),
      if (distanceCm != null && distanceCm.isFinite && distanceCm >= 0)
        'distance_cm': distanceCm,
    };

    final response = await _client
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 4));

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  SlotStatus? _parseFirebaseSlotValue(dynamic value) {
    if (value is bool) {
      return value ? SlotStatus.occupied : SlotStatus.available;
    }

    if (value is num) {
      if (value == 1) {
        return SlotStatus.occupied;
      }
      if (value == 0) {
        return SlotStatus.available;
      }
      return null;
    }

    if (value is String) {
      final normalized = value.trim().toLowerCase();
      switch (normalized) {
        case 'free':
        case 'available':
          return SlotStatus.available;
        case 'occupied':
        case 'busy':
        case 'taken':
          return SlotStatus.occupied;
        case 'reserved':
          return SlotStatus.reserved;
      }
    }

    return null;
  }

  String _firebaseValueForStatus(SlotStatus status) {
    return switch (status) {
      SlotStatus.available => 'free',
      SlotStatus.occupied => 'occupied',
      SlotStatus.reserved => 'reserved',
    };
  }

  String _hardwareLightForStatus(SlotStatus status) {
    return switch (status) {
      SlotStatus.available => 'green',
      SlotStatus.occupied => 'red',
      SlotStatus.reserved => 'yellow',
    };
  }

  Map<String, dynamic> _reservedMetaForStatus({
    required String slotId,
    required SlotStatus status,
  }) {
    if (status == SlotStatus.reserved) {
      return <String, dynamic>{
        'last_reserved_slot_id': slotId.trim().toUpperCase(),
        'last_reserved_value': 'reserved',
      };
    }

    return <String, dynamic>{
      'last_slot_update_id': slotId.trim().toUpperCase(),
      'last_slot_update_value': _firebaseValueForStatus(status),
    };
  }

  String? _firebaseKeyForSlot(String slotId) {
    return switch (slotId.trim().toUpperCase()) {
      'A01' => 'slot1',
      'A02' => 'slot2',
      _ => null,
    };
  }

  void dispose() {
    _client.close();
  }
}
