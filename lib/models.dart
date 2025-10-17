import 'dart:convert';

class Relay {
  String name;
  int powerIndex;
  bool isOn = false; // Runtime state, not persisted

  Relay({required this.name, required this.powerIndex});

  // For JSON serialization for storage
  Map<String, dynamic> toJson() => {'name': name, 'powerIndex': powerIndex};

  factory Relay.fromJson(Map<String, dynamic> json) {
    return Relay(
      name: json['name'],
      powerIndex: json['powerIndex'],
    );
  }
}

class Device {
  String id;
  String name;
  String ip;
  List<Relay> relays;

  Device({required this.id, required this.name, required this.ip, required this.relays});

  // For JSON serialization for storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ip': ip,
        'relays': relays.map((r) => r.toJson()).toList(),
      };

  factory Device.fromJson(Map<String, dynamic> json) {
    var relaysFromJson = json['relays'] as List;
    List<Relay> relayList = relaysFromJson.map((r) => Relay.fromJson(r)).toList();
    return Device(
      id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'],
      ip: json['ip'],
      relays: relayList,
    );
  }
}

// Helper to get a default list of devices
List<Device> getDefaultDevices() {
  return [
    Device(
      id: 'room_device',
      name: 'Room',
      ip: '192.168.1.200',
      relays: [
        Relay(name: 'Fan', powerIndex: 1),
        Relay(name: 'Light', powerIndex: 2),
        Relay(name: 'Tube', powerIndex: 3),
      ],
    ),
    Device(
      id: 'hall_device',
      name: 'Hall',
      ip: '192.168.1.85',
      relays: [
        Relay(name: 'Fan', powerIndex: 1),
        Relay(name: 'Light', powerIndex: 2),
        Relay(name: 'Gate Light', powerIndex: 3),
        Relay(name: 'Tube Light', powerIndex: 4),
      ],
    ),
  ];
}

// Helper to encode a list of devices to a JSON string
String encodeDevices(List<Device> devices) {
  return json.encode(devices.map((d) => d.toJson()).toList());
}

// Helper to decode a JSON string into a list of devices
List<Device> decodeDevices(String jsonString) {
  try {
    final decoded = json.decode(jsonString) as List;
    return decoded.map((d) => Device.fromJson(d)).toList();
  } catch (e) {
    return [];
  }
}
