import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:personalproxy/helpers/user_guide_helper.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';
class DestinationScreen extends StatefulWidget {
  const DestinationScreen({super.key});

  @override
  State<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends State<DestinationScreen> {
  final MapController _mapController = MapController();
  LatLng? _currentPosition;
  LatLng? _selectedDestination;
  List<Marker> _markers = [];
  
  Map<String, dynamic>? _activeDestination;

  // Search Variables
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<dynamic> _searchResults = [];
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initLocation();
    _loadActiveDestination();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UserGuideHelper.showGuideIfFirstTime(
        context: context,
        featureKey: 'destination',
        title: 'Destination Tracking',
        description: 'Set your destination. Once you reach it, PersonalProxy will automatically turn off your active protection modes!',
        icon: Icons.map,
      );
    });
  }

  Future<void> _initLocation() async {
    try {
      Position? position = await Geolocator.getLastKnownPosition();
      
      if (position != null && mounted) {
        setState(() {
          _currentPosition = LatLng(position!.latitude, position!.longitude);
        });
        _mapController.move(_currentPosition!, 14.0);
      }

      position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 5));
      if (mounted) {
        setState(() {
          _currentPosition = LatLng(position!.latitude, position!.longitude);
        });
        _mapController.move(_currentPosition!, 14.0);
      }
    } catch (e) {
      debugPrint("Location initialization failed or timed out: $e");
    }
  }

  Future<void> _loadActiveDestination() async {
    final active = await DatabaseHelper.instance.getActiveDestination();
    setState(() {
      _activeDestination = active;
      if (active != null) {
        final lat = active['latitude'] as double;
        final lng = active['longitude'] as double;
        _selectedDestination = LatLng(lat, lng);
        _updateMarker(_selectedDestination!);
      }
    });
  }

  void _onMapTap(TapPosition tapPosition, LatLng position) {
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedDestination = position;
      _updateMarker(position);
    });
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults.clear();
        _isSearching = false;
      });
      return;
    }
    
    setState(() { _isSearching = true; });

    _debounce = Timer(const Duration(milliseconds: 600), () async {
      try {
        // Using Photon API (Komoot) which is completely free and supports location biasing
        String urlStr = 'https://photon.komoot.io/api/?q=${Uri.encodeComponent(query)}&limit=8';
        if (_currentPosition != null) {
          urlStr += '&lat=${_currentPosition!.latitude}&lon=${_currentPosition!.longitude}';
        }
        
        final url = Uri.parse(urlStr);
        final response = await http.get(url);

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['features'] != null) {
            setState(() {
              _searchResults = data['features'] as List;
              _isSearching = false;
            });
          } else {
            setState(() { _isSearching = false; });
          }
        } else {
          setState(() { _isSearching = false; });
        }
      } catch (e) {
        setState(() { _isSearching = false; });
        debugPrint('Search error: $e');
      }
    });
  }

  Future<void> _onSearchResultTap(dynamic result) async {
    FocusScope.of(context).unfocus();
    
    try {
      final properties = result['properties'];
      final geometry = result['geometry']['coordinates']; // GeoJSON uses [lon, lat]
      
      final String name = properties['name'] ?? properties['street'] ?? properties['city'] ?? 'Selected Location';
      final double lon = geometry[0];
      final double lat = geometry[1];
      
      final LatLng pos = LatLng(lat, lon);
      
      setState(() {
        _searchResults.clear();
        _searchController.text = name;
        _selectedDestination = pos;
        _updateMarker(pos);
      });
      
      _mapController.move(pos, 15.0);
    } catch (e) {
      debugPrint("Error processing place details: $e");
    }
  }

  void _updateMarker(LatLng position) {
    _markers = [
      Marker(
        point: position,
        width: 40,
        height: 40,
        child: const Icon(Icons.location_on, color: Colors.redAccent, size: 40),
      )
    ];
  }

  Future<void> _saveDestination() async {
    if (_selectedDestination == null) return;
    
    final name = _searchController.text.isNotEmpty 
        ? _searchController.text 
        : "Destination ${DateTime.now().hour}:${DateTime.now().minute}";
        
    await DatabaseHelper.instance.addDestination(name, _selectedDestination!.latitude, _selectedDestination!.longitude);
    
    final all = await DatabaseHelper.instance.getDestinations();
    if (all.isNotEmpty) {
      final newest = all.last;
      await DatabaseHelper.instance.setActiveDestination(newest['id'] as int);
    }
    
    _loadActiveDestination();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Destination saved and activated!')));
    }
  }

  Future<void> _clearDestination() async {
    await DatabaseHelper.instance.setActiveDestination(null);
    setState(() {
      _selectedDestination = null;
      _activeDestination = null;
      _searchController.clear();
      _markers.clear();
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Destination cleared.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        final activeMode = context.read<ModeManager>().activeMode;
        AdManager.showInterstitialAd(activeMode, () {
          if (context.mounted) Navigator.pop(context);
        });
      },
      child: Scaffold(
        appBar: AppBar(
        title: const Text('Ride Destination', style: TextStyle(color: Color(0xFF1D263B), fontWeight: FontWeight.bold, fontFamily: 'serif')),
        backgroundColor: const Color(0xFFFAF8F5),
        iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
      ),
      bottomNavigationBar: const AdBannerWidget(activeMode: null),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(20.5937, 78.9629),
              initialZoom: 5.0,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.personalproxy',
              ),
              MarkerLayer(markers: _markers),
            ],
          ),
          
          // Current Location Button
          Positioned(
            right: 16,
            bottom: 200,
            child: FloatingActionButton(
              heroTag: 'loc_btn',
              backgroundColor: Colors.white,
              child: const Icon(Icons.my_location, color: Color(0xFF1D263B)),
              onPressed: () {
                if (_currentPosition != null) {
                  _mapController.move(_currentPosition!, 15.0);
                }
              },
            ),
          ).animate().fade().scale(),

          // Search Bar Overlay
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                LuxuryCard(
                  padding: EdgeInsets.zero,
                  borderRadius: 30,
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: const TextStyle(color: Color(0xFF1D263B)),
                    decoration: InputDecoration(
                      hintText: 'Search Local Places...',
                      hintStyle: const TextStyle(color: Color(0xFF707070)),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFFD2B48C)),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: Color(0xFF1D263B)),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                                FocusScope.of(context).unfocus();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                ),
                if (_isSearching)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(16)),
                    child: const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD2B48C)))),
                  ),
                if (_searchResults.isNotEmpty && !_isSearching)
                  LuxuryCard(
                    padding: EdgeInsets.zero,
                    borderRadius: 24,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final result = _searchResults[index];
                        final properties = result['properties'];
                        
                        // Construct a nice address string
                        List<String> addressParts = [];
                        if (properties['name'] != null) addressParts.add(properties['name']);
                        if (properties['street'] != null) addressParts.add(properties['street']);
                        if (properties['city'] != null || properties['town'] != null || properties['village'] != null) {
                          addressParts.add(properties['city'] ?? properties['town'] ?? properties['village']);
                        }
                        if (properties['state'] != null) addressParts.add(properties['state']);
                        
                        final displayString = addressParts.join(', ');

                        return ListTile(
                          leading: const Icon(Icons.location_on, color: Color(0xFFD2B48C)),
                          title: Text(displayString, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Color(0xFF1D263B))),
                          onTap: () => _onSearchResultTap(result),
                        );
                      },
                    ),
                  ),
              ],
            ).animate().fade(duration: 500.ms, curve: Curves.easeOut).slideY(begin: -0.2, duration: 500.ms, curve: Curves.easeOut),
          ),
          
          // Bottom Container Overlay
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: LuxuryCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 30,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_activeDestination != null) ...[
                    const Text('Active Destination Set', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
                    const SizedBox(height: 8),
                    const Text('Auto SMS will be sent when you reach within 500m of this location.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF707070))),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _clearDestination,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, minimumSize: const Size.fromHeight(40)),
                      child: const Text('Clear Destination', style: TextStyle(color: Colors.white)),
                    ),
                  ] else ...[
                    const Text('Tap on the map to select destination.', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _selectedDestination == null ? null : _saveDestination,
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1D263B), minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                      child: const Text('Set Destination', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ),
          ).animate().fade(duration: 500.ms, curve: Curves.easeOut).slideY(begin: 0.2, duration: 500.ms, curve: Curves.easeOut),
        ],
      ),
    ),
    );
  }
}
