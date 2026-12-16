import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_View_Pharmacy_Store_Map.java`.
class PharmacyMapScreen extends StatelessWidget {
  final double lat;
  final double lng;
  final String title;

  const PharmacyMapScreen({
    super.key,
    this.lat = 0.0,
    this.lng = 0.0,
    this.title = 'Marker',
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final pos = LatLng(lat, lng);

    return Scaffold(
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblSearchPharmacy'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: pos, zoom: 10),
              markers: {
                Marker(
                  markerId: const MarkerId('pharmacy_marker'),
                  position: pos,
                  infoWindow: InfoWindow(title: title),
                ),
              },
              zoomControlsEnabled: true,
              compassEnabled: true,
              myLocationButtonEnabled: true,
            ),
          ),
        ],
      ),
    );
  }
}
