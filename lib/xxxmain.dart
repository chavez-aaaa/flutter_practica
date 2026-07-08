import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart'; // Asegúrate de agregar esta dependencia en tu pubspec.yaml

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  print("MAIN -> Widgets inicializados");
  runApp(const MyApp());
}

Future<void> initializeService() async {
  print("SERVICE -> initializeService()");

  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
      // IMPORTANTE: El ID del canal debe coincidir con el que usa el plugin de manera interna o por defecto
      notificationChannelId: 'my_foreground', 
      initialNotificationTitle: 'Rastreo Activo',
      initialNotificationContent: 'Esperando configuración de endpoint...',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );

  print("SERVICE -> configure terminado");
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  print("==========================");
  print("SERVICIO INICIADO");
  print("==========================");

  DartPluginRegistrant.ensureInitialized();

  const LocationSettings locationSettings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 10,
  );

  StreamSubscription<Position>? positionStream;

  positionStream = Geolocator.getPositionStream(locationSettings: locationSettings).listen(
    (Position position) async {
      print('Nueva ubicación detectada: ${position.latitude}, ${position.longitude}');

      service.invoke('update', {
        "latitude": position.latitude,
        "longitude": position.longitude,
      });

      final prefs = await SharedPreferences.getInstance();
      final String? backendUrl = prefs.getString('backend_url');

      if (backendUrl == null || backendUrl.isEmpty) {
        print('Ubicación retenida: No hay un endpoint configurado aún.');
        return;
      }

      try {
        final response = await http.post(
          Uri.parse(backendUrl),
          headers: <String, String>{
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode(<String, dynamic>{
            'latitude': position.latitude,
            'longitude': position.longitude,
            'timestamp': position.timestamp.toIso8601String(),
          }),
        );

        if (response.statusCode == 200) {
          print('Ubicación enviada con éxito a: $backendUrl');
        } else {
          print('Error en el servidor ($backendUrl): ${response.statusCode}');
        }
      } catch (e) {
        print('Error de red en $backendUrl: $e');
      }
    },
    onError: (error) {
      print('Error en el stream de ubicación: $error');
    },
  );

  service.on('stopService').listen((event) {
    positionStream?.cancel();
    service.stopSelf();
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final TextEditingController _urlController = TextEditingController();
  bool _isServiceRunning = true;

  String _latitude = 'No disponible';
  String _longitude = 'No disponible';
  String _lastUpdate = 'Nunca';
  StreamSubscription? _serviceSubscription;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    print("=================");
    print("UI -> initState()");
    print("=================");

    // Solicitamos de forma estricta los permisos requeridos
    await _requestPermissions();

    print("UI -> permisos procesados");

    await initializeService();

    print("UI -> servicio configurado");

    await _loadSavedUrl();

    _listenToServiceUpdates();

    print("UI -> Listener creado");
  }

  void _listenToServiceUpdates() {
    _serviceSubscription = FlutterBackgroundService().on('update').listen((event) {
      if (event != null && mounted) {
        setState(() {
          _latitude = event['latitude']?.toString() ?? 'No disponible';
          _longitude = event['longitude']?.toString() ?? 'No disponible';
          _lastUpdate = DateTime.now().toString();
        });
      }
    });
  }

  Future<void> _loadSavedUrl() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _urlController.text = prefs.getString('backend_url') ?? '';
    });
  }

  Future<void> _saveUrl() async {
    final String url = _urlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa una URL válida')),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backend_url', url);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Endpoint actualizado: $url')),
    );
  }

  Future<void> _requestPermissions() async {
    // 1. Requerir permiso de Notificaciones (Vital para evitar el crash en Android 13+)
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }

    // 2. Requerir permisos de ubicación nativa
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    
    // Para rastreo continuo en Background, idealmente se necesita "Siempre" (Always)
    if (permission == LocationPermission.whileInUse) {
      permission = await Geolocator.requestPermission();
    }
  }

  @override
  void dispose() {
    _serviceSubscription?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Configurar Rastreador GPS'),
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  elevation: 3,
                  color: Colors.blueGrey[50],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.location_on, color: Colors.blue),
                            SizedBox(width: 8),
                            Text(
                              'Ubicación en Tiempo Real',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildCoordItem('Latitud', _latitude),
                            _buildCoordItem('Longitud', _longitude),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Última lectura: $_lastUpdate',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Endpoint del Backend:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'https://tu-backend.com/api/location',
                    prefixIcon: Icon(Icons.link),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _saveUrl,
                  icon: const Icon(Icons.save),
                  label: const Text('Guardar y Aplicar Endpoint'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue, foregroundColor: Colors.white),
                ),
                const Divider(height: 40),
                ElevatedButton(
                  onPressed: () async {
                    if (_isServiceRunning) {
                      FlutterBackgroundService().invoke('stopService');
                      setState(() {
                        _isServiceRunning = false;
                        _latitude = 'No disponible';
                        _longitude = 'No disponible';
                      });
                    } else {
                      await initializeService();
                      setState(() => _isServiceRunning = true);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isServiceRunning ? Colors.red : Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(_isServiceRunning
                      ? 'Detener Servicio completamente'
                      : 'Iniciar Servicio'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoordItem(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: Colors.blueGrey)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ],
    );
  }
}