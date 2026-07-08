import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.teal),
      home: const GPSHomePage(),
    );
  }
}

class GPSHomePage extends StatefulWidget {
  const GPSHomePage({super.key});

  @override
  State<GPSHomePage> createState() => _GPSHomePageState();
}

class _GPSHomePageState extends State<GPSHomePage> {
  String _latitud = 'Esperando...';
  String _longitud = 'Esperando...';
  String _estado = 'Inicializando...';

  StreamSubscription<Position>? _positionStream;
  Position? _ultimaPosicion;

  final TextEditingController _endpointController =
      TextEditingController(text: "https://mysql-bdflutter.alwaysdata.net");

  @override
  void initState() {
    super.initState();
    _iniciarCapturaGPS();
  }

  Future<void> _iniciarCapturaGPS() async {
    bool servicioHabilitado;
    LocationPermission permiso;

    servicioHabilitado = await Geolocator.isLocationServiceEnabled();

    if (!servicioHabilitado) {
      setState(() {
        _estado = "Por favor activa el GPS.";
      });
      return;
    }

    permiso = await Geolocator.checkPermission();

    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();

      if (permiso == LocationPermission.denied) {
        setState(() {
          _estado = "Permisos denegados.";
        });
        return;
      }
    }

    if (permiso == LocationPermission.deniedForever) {
      setState(() {
        _estado =
            "Los permisos fueron denegados permanentemente desde Ajustes.";
      });
      return;
    }

    setState(() {
      _estado = "Capturando ubicación...";
    });

    const LocationSettings settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 2,
    );

    _positionStream =
        Geolocator.getPositionStream(locationSettings: settings).listen(
      (Position position) {
        _ultimaPosicion = position;

        setState(() {
          _latitud = position.latitude.toStringAsFixed(6);
          _longitud = position.longitude.toStringAsFixed(6);
        });
      },
      onError: (error) {
        setState(() {
          _estado = "Error: $error";
        });
      },
    );
  }

  Future<void> _enviarCoordenadas() async {
    if (_ultimaPosicion == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Todavía no se ha obtenido una ubicación."),
        ),
      );
      return;
    }

    final endpoint = _endpointController.text.trim();

    if (endpoint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Ingrese un endpoint."),
        ),
      );
      return;
    }

    final body = {
      "latitude": _ultimaPosicion!.latitude,
      "longitude": _ultimaPosicion!.longitude,
      "accuracy": _ultimaPosicion!.accuracy,
      "altitude": _ultimaPosicion!.altitude,
      "speed": _ultimaPosicion!.speed,
      "heading": _ultimaPosicion!.heading,
      "timestamp": DateTime.now().toIso8601String(),
    };

    try {
      final response = await http.post(
        Uri.parse(endpoint),
        headers: {
          "Content-Type": "application/json",
        },
        body: jsonEncode(body),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Enviado correctamente. Código: ${response.statusCode}",
          ),
        ),
      );

      debugPrint(response.body);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error al enviar: $e"),
        ),
      );
    }
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    _endpointController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("GPS + Envío JSON"),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.location_on,
              color: Colors.teal[700],
              size: 70,
            ),
            const SizedBox(height: 15),
            Text(
              _estado,
              style: const TextStyle(
                fontSize: 16,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 25),
            const Divider(),
            const SizedBox(height: 10),
            _buildDato("Latitud", _latitud),
            const SizedBox(height: 20),
            _buildDato("Longitud", _longitud),
            const SizedBox(height: 35),
            TextField(
              controller: _endpointController,
              decoration: const InputDecoration(
                labelText: "Endpoint",
                hintText: "https://mi-servidor.com/api/location",
                prefixIcon: Icon(Icons.link),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _enviarCoordenadas,
                icon: const Icon(Icons.send),
                label: const Text(
                  "Enviar coordenadas",
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDato(String titulo, String valor) {
    return Column(
      children: [
        Text(
          titulo.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[700],
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            fontFamily: "monospace",
          ),
        ),
      ],
    );
  }
}