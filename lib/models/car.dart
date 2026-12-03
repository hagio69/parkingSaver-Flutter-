/// 주차 정보
class ParkingInfo {
  final String floor; // 예: "3층", "B2", "M층"
  final String zone; // 예: "A-15"
  final double? latitude;
  final double? longitude;
  final double? altitude; // m (GPS 고도)
  final double? pressure; // hPa (기압)
  final DateTime savedAt;

  const ParkingInfo({
    required this.floor,
    required this.zone,
    this.latitude,
    this.longitude,
    this.altitude,
    this.pressure,
    required this.savedAt,
  });

  bool get hasGps => latitude != null && longitude != null;

  /// "B2 · A-15" 형태
  String get floorAndZone => zone.isEmpty ? floor : '$floor · $zone';

  Map<String, dynamic> toJson() => {
        'floor': floor,
        'zone': zone,
        'latitude': latitude,
        'longitude': longitude,
        'altitude': altitude,
        'pressure': pressure,
        'savedAt': savedAt.toIso8601String(),
      };

  factory ParkingInfo.fromJson(Map<String, dynamic> j) => ParkingInfo(
        floor: j['floor'] as String? ?? '',
        zone: j['zone'] as String? ?? '',
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        altitude: (j['altitude'] as num?)?.toDouble(),
        pressure: (j['pressure'] as num?)?.toDouble(),
        savedAt: DateTime.tryParse(j['savedAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// 차량
class Car {
  final String id;
  final String type; // 차량 종류 (예: SUV)
  final String number; // 차량 번호 (예: 12가 3456)
  final ParkingInfo? parking;

  const Car({
    required this.id,
    required this.type,
    required this.number,
    this.parking,
  });

  Car copyWith({
    String? type,
    String? number,
    ParkingInfo? parking,
    bool clearParking = false,
  }) =>
      Car(
        id: id,
        type: type ?? this.type,
        number: number ?? this.number,
        parking: clearParking ? null : (parking ?? this.parking),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'number': number,
        'parking': parking?.toJson(),
      };

  factory Car.fromJson(Map<String, dynamic> j) => Car(
        id: j['id'] as String,
        type: j['type'] as String? ?? '',
        number: j['number'] as String? ?? '',
        parking: j['parking'] == null
            ? null
            : ParkingInfo.fromJson(Map<String, dynamic>.from(j['parking'] as Map)),
      );
}

/// 차량별 주차 기록 (저장할 때마다 1건씩 누적)
class HistoryEntry {
  final String id;
  final String carId;
  final ParkingInfo parking;

  const HistoryEntry({
    required this.id,
    required this.carId,
    required this.parking,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'carId': carId,
        'parking': parking.toJson(),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        id: j['id'] as String,
        carId: j['carId'] as String,
        parking:
            ParkingInfo.fromJson(Map<String, dynamic>.from(j['parking'] as Map)),
      );
}

/// 층 추천용 기록 (위치 + 고도/기압 + 실제 층)
/// 차량 정보를 지워도 남아 있어서 같은 주차장에 다시 왔을 때 추천에 쓰인다.
class FloorSample {
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? pressure;
  final int level; // 1층=1, B1=-1 (0 없음)
  final DateTime savedAt;

  const FloorSample({
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.pressure,
    required this.level,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() => {
        'lat': latitude,
        'lng': longitude,
        'alt': altitude,
        'p': pressure,
        'level': level,
        'at': savedAt.toIso8601String(),
      };

  factory FloorSample.fromJson(Map<String, dynamic> j) => FloorSample(
        latitude: (j['lat'] as num).toDouble(),
        longitude: (j['lng'] as num).toDouble(),
        altitude: (j['alt'] as num?)?.toDouble(),
        pressure: (j['p'] as num?)?.toDouble(),
        level: j['level'] as int,
        savedAt: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
      );
}
