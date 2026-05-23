import '../models/parking_slot.dart';

class MockParkingData {
  static const int totalSlots = 24;

  static List<ParkingSlot> buildSlots() {
    return List<ParkingSlot>.generate(totalSlots, (index) {
      final slotNumber = index + 1;
      final id = 'A${slotNumber.toString().padLeft(2, '0')}';

      if (slotNumber % 7 == 0) {
        return ParkingSlot(id: id, status: SlotStatus.reserved);
      }
      if (slotNumber % 3 == 0) {
        return ParkingSlot(id: id, status: SlotStatus.occupied);
      }
      return ParkingSlot(id: id, status: SlotStatus.available);
    });
  }

  static const List<PredictionPoint> predictions = [
    PredictionPoint(hour: '06', occupancy: 18),
    PredictionPoint(hour: '08', occupancy: 42),
    PredictionPoint(hour: '10', occupancy: 55),
    PredictionPoint(hour: '12', occupancy: 76),
    PredictionPoint(hour: '14', occupancy: 83),
    PredictionPoint(hour: '16', occupancy: 68),
    PredictionPoint(hour: '18', occupancy: 49),
    PredictionPoint(hour: '20', occupancy: 26),
  ];

  static const List<String> plates = [
    'TN 09 AB 4521',
    'MH 12 XY 2145',
    'KA 05 CQ 9081',
    'DL 01 RT 7440',
  ];
}