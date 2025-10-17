import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import 'models.dart';
import 'settings_screen.dart';

// --- Main App ---
void main() => runApp(const SmartControlApp());

class SmartControlApp extends StatelessWidget {
  const SmartControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Control',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        cardColor: const Color(0xFF1E1E1E),
      ),
      home: const HomeScreen(),
    );
  }
}

// --- Home Screen ---
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Device> _devices = [];
  bool _isLoading = true;
  String? _errorMessage;

  final Map<String, IconData> _icons = {
    'fan': Icons.air,
    'light': Icons.lightbulb_outline,
    'tube': Icons.light_mode_outlined,
    'gate': Icons.garage_outlined,
    'default': Icons.power_settings_new,
  };

  @override
  void initState() {
    super.initState();
    _loadDevicesAndFetchStates();
  }

  IconData _getIconForRelay(String relayName) {
    final lowerCaseName = relayName.toLowerCase();
    if (lowerCaseName.contains('fan')) return _icons['fan']!;
    if (lowerCaseName.contains('gate')) return _icons['gate']!;
    if (lowerCaseName.contains('tube')) return _icons['tube']!;
    if (lowerCaseName.contains('light')) return _icons['light']!;
    return _icons['default']!;
  }

  Future<void> _loadDevicesAndFetchStates() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final prefs = await SharedPreferences.getInstance();
    final devicesJson = prefs.getString('devices');

    if (devicesJson != null && devicesJson.isNotEmpty) {
      _devices = decodeDevices(devicesJson);
    } else {
      _devices = getDefaultDevices();
      // Save default devices for the first time
      await prefs.setString('devices', encodeDevices(_devices));
    }

    await _fetchAllStates();
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchAllStates() async {
    final futures = <Future>[];
    for (var device in _devices) {
      for (var relay in device.relays) {
        futures.add(_fetchState(device, relay));
      }
    }
    try {
      await Future.wait(futures);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Failed to fetch states. Check IPs or network.";
        });
      }
    }
  }

  Future<void> _fetchState(Device device, Relay relay) async {
    try {
      final response = await http.get(Uri.parse('http://${device.ip}/cm?cmnd=Power${relay.powerIndex}')).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            relay.isOn = data['POWER${relay.powerIndex}'] == 'ON';
          });
        }
      }
    } catch (e) {
      return Future.error(e);
    }
  }

  Future<void> _toggleState(Device device, Relay relay) async {
    try {
      setState(() {
        relay.isOn = !relay.isOn;
      });
      await http.get(Uri.parse('http://${device.ip}/cm?cmnd=Power${relay.powerIndex}%20TOGGLE')).timeout(const Duration(seconds: 3));
      await _fetchState(device, relay);
    } catch (e) {
      if (mounted) {
        final errorMsg = "Failed to toggle ${relay.name}.";
        setState(() {
          _errorMessage = errorMsg;
          relay.isOn = !relay.isOn; // Revert optimistic update
        });
        ScaffoldMessenger.of(context)..removeCurrentSnackBar()..showSnackBar(SnackBar(content: Text(errorMsg), backgroundColor: Colors.red));
      }
    }
  }

  void _navigateToSettings() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
    if (result == true && mounted) {
      _loadDevicesAndFetchStates();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Control'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _navigateToSettings,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDevicesAndFetchStates,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: SpinKitFadingCircle(color: Colors.white, size: 50.0))
          : RefreshIndicator(
              onRefresh: _loadDevicesAndFetchStates,
              child: ListView(
                padding: const EdgeInsets.all(8.0),
                children: [
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 16)),
                    ),
                  ..._devices.map((device) => _buildDeviceCard(device)).toList(),
                ],
              ),
            ),
    );
  }

  Widget _buildDeviceCard(Device device) {
    return Card(
      elevation: 4,
      child: ExpansionTile(
        title: Text(device.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        subtitle: Text('IP: ${device.ip}'),
        leading: Icon(device.name.toLowerCase().contains('room') ? Icons.king_bed_outlined : Icons.living_outlined),
        initiallyExpanded: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Wrap(
              spacing: 16.0,
              runSpacing: 16.0,
              alignment: WrapAlignment.center,
              children: device.relays.map((relay) {
                return _buildDeviceControl(relay.name, _getIconForRelay(relay.name), relay.isOn, () => _toggleState(device, relay));
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceControl(String name, IconData icon, bool isOn, VoidCallback onTap) {
    final color = isOn ? Colors.amber : Colors.grey[600];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 100,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color!, width: 1.5),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(name, style: TextStyle(color: color, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
