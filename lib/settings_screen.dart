import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

// --- Screen to list all configured devices ---
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<Device> _devices = [];

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final devicesJson = prefs.getString('devices');
    if (devicesJson != null) {
      setState(() {
        _devices = decodeDevices(devicesJson);
      });
    } else {
      setState(() {
        _devices = getDefaultDevices();
      });
    }
  }

  Future<void> _saveDevices() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('devices', encodeDevices(_devices));
  }

  void _addDevice() async {
    final newDevice = await Navigator.push<Device>(
      context,
      MaterialPageRoute(builder: (context) => const DeviceEditScreen()),
    );
    if (newDevice != null) {
      setState(() {
        _devices.add(newDevice);
      });
      await _saveDevices();
    }
  }

  void _editDevice(int index) async {
    final updatedDevice = await Navigator.push<Device>(
      context,
      MaterialPageRoute(builder: (context) => DeviceEditScreen(device: _devices[index])),
    );
    if (updatedDevice != null) {
      setState(() {
        _devices[index] = updatedDevice;
      });
      await _saveDevices();
    }
  }

  void _deleteDevice(int index) {
    setState(() {
      _devices.removeAt(index);
    });
    _saveDevices();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Devices'),
        leading: BackButton(onPressed: () => Navigator.pop(context, true)),
      ),
      body: ListView.builder(
        itemCount: _devices.length,
        itemBuilder: (context, index) {
          final device = _devices[index];
          return ListTile(
            title: Text(device.name),
            subtitle: Text(device.ip),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => _editDevice(index)),
                IconButton(icon: const Icon(Icons.delete), onPressed: () => _deleteDevice(index)),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addDevice,
        child: const Icon(Icons.add),
      ),
    );
  }
}

// --- Screen to add or edit a single device and its relays ---
class DeviceEditScreen extends StatefulWidget {
  final Device? device;

  const DeviceEditScreen({super.key, this.device});

  @override
  State<DeviceEditScreen> createState() => _DeviceEditScreenState();
}

class _DeviceEditScreenState extends State<DeviceEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late String _deviceName;
  late String _deviceIp;
  late List<Relay> _relays;

  @override
  void initState() {
    super.initState();
    _deviceName = widget.device?.name ?? '';
    _deviceIp = widget.device?.ip ?? '';
    _relays = widget.device?.relays.map((r) => Relay(name: r.name, powerIndex: r.powerIndex)).toList() ?? [];
  }

  void _addRelay() {
    setState(() {
      _relays.add(Relay(name: '', powerIndex: _relays.length + 1));
    });
  }

  void _removeRelay(int index) {
    setState(() {
      _relays.removeAt(index);
    });
  }

  void _saveDevice() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      final deviceId = widget.device?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
      final newDevice = Device(id: deviceId, name: _deviceName, ip: _deviceIp, relays: _relays);
      Navigator.pop(context, newDevice);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device == null ? 'Add Device' : 'Edit Device'),
        actions: [IconButton(icon: const Icon(Icons.save), onPressed: _saveDevice)],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            TextFormField(
              initialValue: _deviceName,
              decoration: const InputDecoration(labelText: 'Device Name'),
              validator: (value) => value!.isEmpty ? 'Please enter a name' : null,
              onSaved: (value) => _deviceName = value!,
            ),
            TextFormField(
              initialValue: _deviceIp,
              decoration: const InputDecoration(labelText: 'IP Address'),
              validator: (value) => value!.isEmpty ? 'Please enter an IP address' : null,
              onSaved: (value) => _deviceIp = value!,
            ),
            const SizedBox(height: 20),
            Text('Relays', style: Theme.of(context).textTheme.titleLarge),
            ..._relays.asMap().entries.map((entry) {
              int index = entry.key;
              Relay relay = entry.value;
              return Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      initialValue: relay.name,
                      decoration: const InputDecoration(labelText: 'Relay Name'),
                      onChanged: (value) => relay.name = value,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      initialValue: relay.powerIndex.toString(),
                      decoration: const InputDecoration(labelText: 'Power Index'),
                      keyboardType: TextInputType.number,
                      onChanged: (value) => relay.powerIndex = int.tryParse(value) ?? 0,
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _removeRelay(index)),
                ],
              );
            }).toList(),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _addRelay,
              icon: const Icon(Icons.add),
              label: const Text('Add Relay'),
            ),
          ],
        ),
      ),
    );
  }
}
