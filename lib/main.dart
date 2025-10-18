import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:home_widget/home_widget.dart';
import 'package:app_links/app_links.dart';

import 'models.dart';
import 'settings_screen.dart';

// --- Background Callback ---
import 'package:shared_preferences/shared_preferences.dart';

@pragma('vm:entry-point')
Future<void> backgroundCallback(Uri? uri) async {
  if (uri == null) return;

  // Example: myapp://toggle?device=room_device&relay=1
  final deviceId = uri.queryParameters['device'];
  final relayIndex = int.tryParse(uri.queryParameters['relay'] ?? '');

  if (deviceId != null && relayIndex != null) {
    // Load devices from shared_preferences
    final prefs = await SharedPreferences.getInstance();
    final devicesJson = prefs.getString('devices');
    if (devicesJson == null) return;

    final devices = decodeDevices(devicesJson);

      try {
        final device = devices.firstWhere((d) => d.id == deviceId);
        final relay = device.relays.firstWhere((r) => r.powerIndex == relayIndex);

        // Fetch current state
        final response = await http.get(Uri.parse('http://${device.ip}/cm?cmnd=Power${relay.powerIndex}'));
        if (response.statusCode != 200) return;

        final data = json.decode(response.body);
        final currentState = data['POWER${relay.powerIndex}'] == 'ON';

        // Toggle relay
        final newState = !currentState;
        final cmd = newState ? 'ON' : 'OFF';
        final url = Uri.parse('http://${device.ip}/cm?cmnd=Power${relay.powerIndex}%20$cmd');
        await http.get(url);

        // Update state locally
        relay.isOn = newState;
        await prefs.setString('devices', encodeDevices(devices));
      } catch (e) {
        // Device or relay not found
        return;
      }
  }
}

// --- Main App ---
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  HomeWidget.setAppGroupId('group.smart_room');
  HomeWidget.registerBackgroundCallback(backgroundCallback);
  runApp(const SmartControlApp());
}

class SmartControlApp extends StatelessWidget {
  const SmartControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Habitat',
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        cardColor: const Color(0xFF1E1E1E),
      ),
      routes: {
        '/': (context) => const HomeScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name?.startsWith('/widget-config') == true) {
          final uri = Uri.parse(settings.name!);
          final widgetId = uri.queryParameters['widgetId'];
          return MaterialPageRoute(
            builder: (context) {
              return WidgetConfigurationScreen(widgetId: widgetId);
            },
          );
        }
        return null;
      },
      initialRoute: '/',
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

  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _loadDevicesAndFetchStates();
    _initAppLinks();
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _initAppLinks() {
    _appLinks = AppLinks();

    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleUri(uri);
    });
  }

  void _handleUri(Uri uri) {
    if (uri.host == 'click') {
      backgroundCallback(uri);
    }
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
      final errorMsg = "Failed to toggle ${relay.name}.";
      if (mounted) {
        setState(() {
          _errorMessage = errorMsg;
          relay.isOn = !relay.isOn;
        });
        ScaffoldMessenger.of(context)..removeCurrentSnackBar()..showSnackBar(SnackBar(content: Text(errorMsg), backgroundColor: Colors.red));
      }
    }
  }

  void _navigateToSettings() async {
    final result = await Navigator.pushNamed(context, '/settings');
    if (result == true && mounted) {
      _loadDevicesAndFetchStates();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Habitat'),
        actions: [
          IconButton(icon: const Icon(Icons.settings), onPressed: _navigateToSettings),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDevicesAndFetchStates),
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

// --- Widget Configuration Screen ---
class WidgetConfigurationScreen extends StatefulWidget {
  final String? widgetId;
  const WidgetConfigurationScreen({super.key, this.widgetId});

  @override
  State<WidgetConfigurationScreen> createState() => _WidgetConfigurationScreenState();
}

class _WidgetConfigurationScreenState extends State<WidgetConfigurationScreen> {
  static const platform = MethodChannel('com.example.habitat/widget_config');
  List<Device> _devices = [];
  int? _widgetId;

  @override
  void initState() {
    super.initState();
    _widgetId = int.tryParse(widget.widgetId ?? '');
    if (_widgetId == null || _widgetId == 0) {
      print("HabitatWidget Error: Invalid widget ID received in configuration screen.");
    } else {
      print("HabitatWidget: Configuring widget with ID: $_widgetId");
      _loadDevices();
    }
  }

  Future<void> _loadDevices() async {
    print("HabitatWidget: _loadDevices called.");
    final prefs = await SharedPreferences.getInstance();
    final devicesJson = prefs.getString('devices');

    print("HabitatWidget: Read 'devices' JSON from SharedPreferences: $devicesJson");

    if (devicesJson == null || devicesJson.isEmpty) {
      print("HabitatWidget: No devices found in SharedPreferences, loading defaults.");
      setState(() {
        _devices = getDefaultDevices();
      });
      return;
    }

    try {
      final decoded = json.decode(devicesJson) as List;
      if (decoded.isEmpty) {
        print("HabitatWidget: Decoded device list is empty, loading defaults.");
        setState(() {
          _devices = getDefaultDevices();
        });
      } else {
        print("HabitatWidget: Successfully decoded ${decoded.length} devices.");
        setState(() {
          _devices = decoded.map((d) => Device.fromJson(d)).toList();
        });
      }
    } catch (e) {
      print("HabitatWidget: Error decoding devices JSON: $e. Loading default devices.");
      setState(() {
        _devices = getDefaultDevices();
      });
    }
  }

  Future<void> _selectRelay(Device device, Relay relay) async {
    if (_widgetId == null) return;

    final relayInfo = {
      'deviceId': device.id,
      'powerIndex': relay.powerIndex,
    };

    try {
      // Pass all data back to the native activity to save and update the widget
      await platform.invokeMethod('close', {
        'widgetId': _widgetId,
        'relayName': relay.name,
        'isOn': relay.isOn,
        'relayJson': json.encode(relayInfo),
      });
    } on PlatformException {
      // Handle error if needed
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configure Widget')),
      body: _devices.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _devices.length,
              itemBuilder: (context, deviceIndex) {
                final device = _devices[deviceIndex];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(device.name, style: Theme.of(context).textTheme.titleLarge),
                    ),
                    ...device.relays.map((relay) {
                      return ListTile(
                        title: Text(relay.name),
                        onTap: () => _selectRelay(device, relay),
                      );
                    }).toList(),
                    const Divider(),
                  ],
                );
              },
            ),
    );
  }
}