enum SlotStatus {
  available,
  occupied,
  reserved,
}

class ParkingSlot {
  const ParkingSlot({required this.id, required this.status});

  final String id;
  final SlotStatus status;

  ParkingSlot copyWith({String? id, SlotStatus? status}) {
    return ParkingSlot(
      id: id ?? this.id,
      status: status ?? this.status,
    );
  }
}

class PredictionPoint {
  const PredictionPoint({required this.hour, required this.occupancy});

  final String hour;
  final int occupancy;
}

class VehicleEntryEvent {
  const VehicleEntryEvent({
    required this.plate,
    required this.status,
    required this.feedback,
    required this.timestamp,
  });

  final String plate;
  final String status;
  final String feedback;
  final DateTime timestamp;
}