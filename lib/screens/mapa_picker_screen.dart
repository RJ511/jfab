import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Full-screen map picker (OpenStreetMap, no API key).
///
/// Usage:
/// ```dart
/// final loc = await Navigator.push<String>(
///   context,
///   MaterialPageRoute(builder: (_) => const MapaPickerScreen()),
/// );
/// if (loc != null) _locCtrl.text = loc;
/// ```
///
/// Returns a string like:
///   "Rua das Flores, Amiais de Baixo, Portugal\nhttps://maps.google.com/?q=lat,lon"
/// or, if reverse geocoding fails:
///   "39.456789, -8.123456\nhttps://maps.google.com/?q=39.456789,-8.123456"
class MapaPickerScreen extends StatefulWidget {
  final double? latitude;
  final double? longitude;

  const MapaPickerScreen({super.key, this.latitude, this.longitude});

  @override
  State<MapaPickerScreen> createState() => _MapaPickerScreenState();
}

class _MapaPickerScreenState extends State<MapaPickerScreen> {
  LatLng? _selecionado;
  String? _morada;
  bool _geocodificando = false;

  // Default centre — Amiais de Baixo
  static const _centro = LatLng(39.44339, -8.73447);

  @override
  void initState() {
    super.initState();
    if (widget.latitude != null && widget.longitude != null) {
      _selecionado = LatLng(widget.latitude!, widget.longitude!);
      _reverseGeocode(_selecionado!);
    }
  }

  Future<void> _reverseGeocode(LatLng pos) async {
    if (!mounted) return;
    setState(() {
      _geocodificando = true;
      _morada = null;
    });
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        '?format=json'
        '&lat=${pos.latitude}'
        '&lon=${pos.longitude}'
        '&accept-language=pt'
        '&zoom=18',
      );
      final resp = await http.get(url, headers: {'User-Agent': 'JFAB/1.0'});
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final displayName = data['display_name'] as String?;
        if (displayName != null && mounted) {
          setState(() => _morada = displayName);
        }
      }
    } catch (_) {
      // Reverse geocoding is best-effort; fall back to raw coords.
    }
    if (mounted) setState(() => _geocodificando = false);
  }

  String _formatarResultado(LatLng pos) {
    final lat = pos.latitude.toStringAsFixed(6);
    final lon = pos.longitude.toStringAsFixed(6);
    final mapsUrl = 'https://maps.google.com/?q=$lat,$lon';
    if (_morada != null && _morada!.isNotEmpty) {
      return '$_morada\n$mapsUrl';
    }
    return '$lat, $lon\n$mapsUrl';
  }

  void _confirmar() {
    if (_selecionado != null) {
      Navigator.of(context).pop(_formatarResultado(_selecionado!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = _selecionado;
    final canConfirm = pos != null && !_geocodificando;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Selecionar localização'),
        actions: [
          TextButton(
            onPressed: canConfirm ? _confirmar : null,
            child: Text(
              'Confirmar',
              style: TextStyle(
                color: canConfirm
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onPrimary.withAlpha(100),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: pos ?? _centro,
              initialZoom: pos != null ? 16.0 : 14.0,
              onTap: (_, point) {
                setState(() => _selecionado = point);
                _reverseGeocode(point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.example.jfab',
                // Esri World Imagery — free satellite tiles, no API key
                maxNativeZoom: 19,
              ),
              // Road network overlay — streets, highways, routes
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.example.jfab',
                maxNativeZoom: 19,
              ),
              // Labels + POI overlay — cities, villages, landmarks, POIs
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.example.jfab',
                maxNativeZoom: 19,
              ),
              if (pos != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: pos,
                      width: 44,
                      height: 44,
                      child: const Icon(
                        Icons.location_pin,
                        color: Colors.red,
                        size: 44,
                        shadows: [Shadow(blurRadius: 6, color: Colors.black38)],
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Instruction banner (top)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: const [
                    Icon(Icons.touch_app, size: 16, color: Colors.blueGrey),
                    SizedBox(width: 6),
                    Text(
                      'Toque no mapa para colocar o marcador',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom panel — location info + confirm button
          if (pos != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Card(
                margin: EdgeInsets.zero,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                elevation: 8,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    MediaQuery.of(context).padding.bottom + 16,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            size: 16,
                            color: Colors.red,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Local selecionado',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          Text(
                            '${pos.latitude.toStringAsFixed(5)}, '
                            '${pos.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.blueGrey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (_geocodificando)
                        const LinearProgressIndicator()
                      else if (_morada != null)
                        Text(
                          _morada!,
                          style: const TextStyle(fontSize: 13),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        const Text(
                          'Sem morada disponível',
                          style: TextStyle(
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            color: Colors.blueGrey,
                          ),
                        ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: canConfirm ? _confirmar : null,
                          icon: const Icon(Icons.check),
                          label: const Text('Usar esta localização'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
