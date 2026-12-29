import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strayspark/constants/app_constants.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/providers/auth_provider.dart';
import 'package:strayspark/providers/feeding_point_provider.dart';
import 'package:strayspark/widgets/app_button.dart';
import 'package:strayspark/widgets/app_empty_state.dart';
import 'package:strayspark/widgets/app_error_state.dart';
import 'package:url_launcher/url_launcher.dart';

class FeedingMapScreen extends StatefulWidget {
  const FeedingMapScreen({
    super.key,
    required this.authProvider,
    required this.feedingPointProvider,
    this.showScaffold = true,
  });

  final AuthProvider authProvider;
  final FeedingPointProvider feedingPointProvider;
  final bool showScaffold;

  @override
  State<FeedingMapScreen> createState() => _FeedingMapScreenState();
}

class _FeedingMapScreenState extends State<FeedingMapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  Position? _position;
  String _search = '';
  double _radiusKm = 0;
  String? _locationMessage;
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.feedingPointProvider.loadApproved());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  List<FeedingPointModel> get _visiblePoints {
    final points = widget.feedingPointProvider.approvedFeedingPoints;
    final query = _search.trim().toLowerCase();
    return points
        .where((point) {
          if (point.latitude == null || point.longitude == null) return false;
          final matchesSearch =
              query.isEmpty ||
              point.name.toLowerCase().contains(query) ||
              point.address.toLowerCase().contains(query);
          if (!matchesSearch) return false;
          if (_radiusKm == 0 || _position == null) return true;
          final distance = Geolocator.distanceBetween(
            _position!.latitude,
            _position!.longitude,
            point.latitude!,
            point.longitude!,
          );
          return distance <= _radiusKm * 1000;
        })
        .toList(growable: false);
  }

  Future<void> _getLocation({bool moveToLocation = true}) async {
    setState(() {
      _isGettingLocation = true;
      _locationMessage = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(
          () => _locationMessage =
              'Location services are turned off. Enable GPS and try again.',
        );
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        setState(
          () => _locationMessage = 'Location permission was denied. Allow location access to find nearby points.',
        );
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        setState(
          () => _locationMessage = 'Location permission is blocked. Enable it in Android app settings.',
        );
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() => _position = position);
      if (moveToLocation) {
        _mapController.move(LatLng(position.latitude, position.longitude), 14);
      }
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(
          () => _locationMessage =
              'Turn on location services to determine your position.',
        );
      }
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _locationMessage =
              'Location permission is needed to calculate distances.',
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _locationMessage =
              'Could not get a GPS fix. Check the signal and try again.',
        );
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _locationMessage =
              'Unable to access the device location. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  Future<void> _openDirections(FeedingPointModel point) async {
    if (point.latitude == null || point.longitude == null) return;
    final destination =
        '${point.latitude!.toStringAsFixed(6)},${point.longitude!.toStringAsFixed(6)}';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destination',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open navigation directions.')),
      );
    }
  }

  double? _distanceKm(FeedingPointModel point) {
    if (_position == null ||
        point.latitude == null ||
        point.longitude == null) {
      return null;
    }
    final meters = Geolocator.distanceBetween(
      _position!.latitude,
      _position!.longitude,
      point.latitude!,
      point.longitude!,
    );
    return meters / 1000;
  }

  void _selectPoint(FeedingPointModel point) {
    if (point.latitude == null || point.longitude == null) return;
    _mapController.move(LatLng(point.latitude!, point.longitude!), 16);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _FeedingPointMapDetails(
        point: point,
        distanceKm: _distanceKm(point),
        onDirections: () => _openDirections(point),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: widget.feedingPointProvider,
      builder: (context, _) => _buildContent(context),
    );
    if (!widget.showScaffold) {
      return SafeArea(child: content);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Approved feeding map')),
      body: SafeArea(child: content),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (widget.feedingPointProvider.isLoading &&
        widget.feedingPointProvider.approvedFeedingPoints.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (widget.feedingPointProvider.hasError &&
        widget.feedingPointProvider.approvedFeedingPoints.isEmpty) {
      return AppErrorState(
        title: 'Unable to load the feeding map',
        message: widget.feedingPointProvider.error!.message,
        onRetry: () => unawaited(widget.feedingPointProvider.loadApproved()),
      );
    }

    final points = _visiblePoints;
    final approvedCount =
        widget.feedingPointProvider.approvedFeedingPoints.length;
    final initialCenter = points.isNotEmpty
        ? LatLng(points.first.latitude!, points.first.longitude!)
        : const LatLng(20.593684, 78.96288);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Search name or address',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
              const SizedBox(height: AppConstants.spacingSm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isGettingLocation
                          ? null
                          : () => _getLocation(),
                      icon: _isGettingLocation
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: Text(
                        _isGettingLocation
                            ? 'Locating'
                            : _position == null
                            ? 'Use my location'
                            : 'Update location',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.spacingSm),
                  Expanded(
                    child: DropdownButtonFormField<double>(
                      initialValue: _radiusKm,
                      decoration: const InputDecoration(
                        labelText: 'Nearby',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('All')),
                        DropdownMenuItem(value: 5, child: Text('Within 5 km')),
                        DropdownMenuItem(
                          value: 10,
                          child: Text('Within 10 km'),
                        ),
                        DropdownMenuItem(
                          value: 25,
                          child: Text('Within 25 km'),
                        ),
                        DropdownMenuItem(
                          value: 50,
                          child: Text('Within 50 km'),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _radiusKm = value ?? 0);
                        if (_radiusKm > 0 && _position == null) {
                          unawaited(_getLocation(moveToLocation: false));
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (_locationMessage != null) ...[
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  _locationMessage!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: approvedCount == 0
              ? const AppEmptyState(
                  title: 'No approved feeding locations',
                  description: 'Approved locations with GPS coordinates will appear here.',
                  icon: Icons.location_off_outlined,
                )
              : points.isEmpty
              ? const AppEmptyState(
                  title: 'No matching locations',
                  description: 'Try clearing the search or increasing the nearby radius.',
                  icon: Icons.search_off_rounded,
                )
              : Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: initialCenter,
                        initialZoom: points.length == 1 ? 14 : 11,
                        onTap: (_, _) {},
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.strayspark.app',
                        ),
                        if (_position != null)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(
                                  _position!.latitude,
                                  _position!.longitude,
                                ),
                                width: 28,
                                height: 28,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.near_me_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        MarkerLayer(
                          markers: [
                            for (final point in points)
                              Marker(
                                point: LatLng(
                                  point.latitude!,
                                  point.longitude!,
                                ),
                                width: 44,
                                height: 44,
                                child: GestureDetector(
                                  onTap: () => _selectPoint(point),
                                  child: Icon(
                                    Icons.location_on_rounded,
                                    size: 44,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    Positioned(
                      right: AppConstants.spacingMd,
                      bottom: AppConstants.spacingMd,
                      child: FloatingActionButton.small(
                        tooltip: 'Use my location',
                        onPressed: _isGettingLocation
                            ? null
                            : () => _getLocation(),
                        child: const Icon(Icons.my_location_rounded),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _FeedingPointMapDetails extends StatelessWidget {
  const _FeedingPointMapDetails({
    required this.point,
    required this.distanceKm,
    required this.onDirections,
  });

  final FeedingPointModel point;
  final double? distanceKm;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spacingLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(point.name, style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppConstants.spacingSm),
          Text(
            point.address,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (distanceKm != null) ...[
            const SizedBox(height: AppConstants.spacingSm),
            Text(
              distanceKm! < 1
                  ? '${(distanceKm! * 1000).round()} m away'
                  : '${distanceKm!.toStringAsFixed(1)} km away',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
          const SizedBox(height: AppConstants.spacingMd),
          Text('Animals: ${point.animalType} · ${point.animalCount}'),
          const SizedBox(height: AppConstants.spacingXs),
          Text('Feeding: ${point.feedingRequirements}'),
          if (point.description case final description?) ...[
            const SizedBox(height: AppConstants.spacingXs),
            Text(description),
          ],
          const SizedBox(height: AppConstants.spacingMd),
          AppButton(
            label: 'Open directions',
            icon: Icons.directions_rounded,
            expanded: true,
            onPressed: onDirections,
          ),
        ],
      ),
    );
  }
}
