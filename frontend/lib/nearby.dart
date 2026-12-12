import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

typedef ShopCoordinates = ({double lat, double lng});

class SourceLink extends StatelessWidget {
  const SourceLink({
    super.key,
    required this.uri,
    required this.label,
    required this.icon,
  });
  final Uri uri;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Link(
    uri: uri,
    target: LinkTarget.blank,
    builder: (context, followLink) => OutlinedButton.icon(
      onPressed: followLink,
      icon: Icon(icon, size: 18),
      label: Text(label),
    ),
  );
}

class MumbaiShopFinder extends StatefulWidget {
  const MumbaiShopFinder({
    super.key,
    required this.phone,
    required this.issue,
    required this.loadShops,
    required this.privacyUri,
  });
  final String phone;
  final String issue;
  final Uri privacyUri;
  final Future<Map<String, dynamic>> Function(
    String area,
    String kind,
    ShopCoordinates? coordinates,
  )
  loadShops;

  @override
  State<MumbaiShopFinder> createState() => _MumbaiShopFinderState();
}

const branches = [
  (
    name: 'Cashify · Andheri West',
    area: 'Andheri West',
    pin: '400058',
    address: 'Sukhamani Building, S. V. Road',
    source:
        'https://www.cashify.in/offline-stores/cashify-store-andheri-in-mumbai',
  ),
  (
    name: 'Cashify · Ghatkopar Metro',
    area: 'Ghatkopar Metro',
    pin: '400086',
    address: 'Ground floor, Ghatkopar Railway & Metro Station',
    source:
        'https://www.cashify.in/offline-stores/cashify-store-ghatkopar-metro-in-mumbai',
  ),
];

class _MumbaiShopFinderState extends State<MumbaiShopFinder> {
  final areaInput = TextEditingController();
  String area = '';
  String kind = 'repair';
  ShopCoordinates? coordinates;
  String? locationMessage;
  bool locating = false;
  Future<Map<String, dynamic>>? results;

  @override
  void didUpdateWidget(covariant MumbaiShopFinder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phone != widget.phone || oldWidget.issue != widget.issue) {
      results = null;
    }
  }

  void search() =>
      setState(() => results = widget.loadShops(area, kind, coordinates));

  Future<void> useLocation() async {
    setState(() {
      locating = true;
      locationMessage = null;
    });
    try {
      if (!kIsWeb) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          throw StateError('Location permission unavailable');
        }
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      if (position.latitude < 18.88 ||
          position.latitude > 19.33 ||
          position.longitude < 72.76 ||
          position.longitude > 73.12) {
        setState(
          () => locationMessage =
              'Your location is outside the Mumbai pilot. Enter a Mumbai neighbourhood or PIN.',
        );
        return;
      }
      setState(() {
        coordinates = (
          lat: double.parse(position.latitude.toStringAsFixed(3)),
          lng: double.parse(position.longitude.toStringAsFixed(3)),
        );
        area = '';
        areaInput.clear();
        locationMessage =
            'Using your approximate location. Enter a neighbourhood or PIN to switch back.';
        results = widget.loadShops(area, kind, coordinates);
      });
    } catch (_) {
      if (mounted)
        setState(
          () => locationMessage =
              'Location is unavailable. Enter a neighbourhood or PIN to search.',
        );
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  void dispose() {
    areaInput.dispose();
    super.dispose();
  }

  Uri mapsSearch(String query) => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final areaFilter = area.toLowerCase();
    final matches = branches
        .where(
          (branch) =>
              areaFilter.isEmpty ||
              areaFilter == 'mumbai' ||
              branch.area.toLowerCase().contains(areaFilter) ||
              branch.pin == areaFilter,
        )
        .toList();
    final location = coordinates != null
        ? '${coordinates!.lat},${coordinates!.lng}'
        : area.isEmpty
        ? 'Mumbai'
        : (areaFilter.contains('mumbai') ? area : '$area, Mumbai');
    final device = widget.phone.split(' · ').first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Find shops in Mumbai',
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Search by neighbourhood or PIN code for a repair quote or refurbished phone.',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: areaInput,
          enabled: !locating,
          maxLength: 60,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Neighbourhood or PIN code',
            hintText: 'Andheri or 400058',
            prefixIcon: Icon(Icons.location_on_outlined),
            counterText: '',
          ),
          onSubmitted: (_) => search(),
          onChanged: (value) => setState(() {
            area = value.trim().replaceAll(RegExp(r'\s+'), ' ');
            coordinates = null;
            locationMessage = null;
            results = null;
          }),
        ),
        if (locationMessage case final String message)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(liveRegion: true, child: Text(message)),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Repair'),
              selected: kind == 'repair',
              onSelected: (_) => setState(() {
                kind = 'repair';
                results = null;
              }),
            ),
            ChoiceChip(
              label: const Text('Refurbished'),
              selected: kind == 'refurbished',
              onSelected: (_) => setState(() {
                kind = 'refurbished';
                results = null;
              }),
            ),
            FilledButton.icon(
              onPressed: locating ? null : search,
              icon: const Icon(Icons.search),
              label: const Text('Search shops'),
            ),
            OutlinedButton.icon(
              onPressed: locating ? null : useLocation,
              icon: const Icon(Icons.my_location),
              label: Text(locating ? 'Getting location…' : 'Use my location'),
            ),
            SourceLink(
              uri: widget.privacyUri,
              label: 'Search terms and privacy',
              icon: Icons.info_outline,
            ),
          ],
        ),
        if (results != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: FutureBuilder(
              future: results,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator(
                    semanticsLabel: 'Searching Mumbai shops',
                  );
                }
                if (snapshot.hasError) {
                  return const Text(
                    'Shop search is temporarily unavailable. Try again or open Google Maps.',
                  );
                }
                final data = snapshot.requireData;
                if (data['status'] == 'unconfigured') {
                  return const Text(
                    'In-app shop search requires a Places key. The branch directory and Maps links are available below.',
                  );
                }
                final shops = (data['shops'] as List)
                    .cast<Map<String, dynamic>>();
                if (shops.isEmpty) {
                  return const Text(
                    'No shops found. Try a nearby neighbourhood or open Google Maps.',
                  );
                }
                return _ShopResults(shops: shops, repair: kind == 'repair');
              },
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SourceLink(
              uri: mapsSearch(
                'phone repair $device ${widget.issue} near $location',
              ),
              label: 'Repair shops in Maps',
              icon: Icons.build_outlined,
            ),
            SourceLink(
              uri: mapsSearch(
                'refurbished phone stores $device near $location',
              ),
              label: 'Refurbished shops in Maps',
              icon: Icons.storefront_outlined,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Pilot branch directory', style: text.titleMedium),
        if (matches.isEmpty)
          const Text(
            'No branches in this pilot list match your search. Use Google Maps to look for more shops.',
          )
        else
          for (final branch in matches)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.name,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('${branch.address} · ${branch.pin}'),
                    const SizedBox(height: 6),
                    const Text(
                      'Call to check stock or request a repair quote.',
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SourceLink(
                          uri: Uri.parse(branch.source),
                          label: 'Store details',
                          icon: Icons.storefront_outlined,
                        ),
                        SourceLink(
                          uri: mapsSearch(
                            '${branch.name}, ${branch.address}, Mumbai ${branch.pin}',
                          ),
                          label: 'Open in Maps',
                          icon: Icons.map_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _ShopResults extends StatelessWidget {
  const _ShopResults({required this.shops, required this.repair});
  final List<Map<String, dynamic>> shops;
  final bool repair;

  @override
  Widget build(BuildContext context) {
    final lowest = shops.first['offer']?['price_paise'];
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Google Maps',
              style: text.titleSmall?.copyWith(fontFamily: 'Roboto'),
            ),
            if (const bool.fromEnvironment('SHOW_SHOP_MAP'))
              _ShopMap(shops: shops),
            if (lowest == null)
              const Text('Awaiting confirmed prices for these shops.'),
            for (final shop in shops)
              _ShopResult(shop: shop, repair: repair, lowest: lowest),
          ],
        ),
      ),
    );
  }
}

class _ShopMap extends StatelessWidget {
  const _ShopMap({required this.shops});
  final List<Map<String, dynamic>> shops;

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>{};
    for (final shop in shops) {
      final location = shop['location'] as Map<String, dynamic>?;
      final latitude = location?['latitude'] as num?;
      final longitude = location?['longitude'] as num?;
      if (latitude == null || longitude == null) continue;
      markers.add(
        Marker(
          markerId: MarkerId(
            shop['maps_url'] ?? '${shop['name']}:$latitude:$longitude',
          ),
          position: LatLng(latitude.toDouble(), longitude.toDouble()),
          infoWindow: InfoWindow(title: shop['name']),
        ),
      );
    }
    if (markers.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        height: 260,
        child: GoogleMap(
          key: ValueKey(
            markers.map((marker) => marker.markerId.value).join('|'),
          ),
          initialCameraPosition: CameraPosition(
            target: markers.first.position,
            zoom: 12,
          ),
          markers: markers,
          myLocationButtonEnabled: false,
        ),
      ),
    );
  }
}

class _ShopResult extends StatelessWidget {
  const _ShopResult({
    required this.shop,
    required this.repair,
    required this.lowest,
  });
  final Map<String, dynamic> shop;
  final bool repair;
  final int? lowest;

  @override
  Widget build(BuildContext context) {
    final offer = shop['offer'] as Map<String, dynamic>?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Text(shop['name'], style: Theme.of(context).textTheme.titleMedium),
        if (shop['address'] case final String address) Text(address),
        if (offer == null)
          Text(repair ? 'Get a quote' : 'Call to check stock')
        else ...[
          Text(
            "${formatPaise(offer['price_paise'])} · "
            "${repair ? 'Confirmed installed total' : 'Pickup confirmed'}",
          ),
          if (offer['price_paise'] == lowest)
            const Text('Lowest confirmed price in these results'),
          Text("Checked ${(offer['checked_at'] as String).split('T').first}"),
          SourceLink(
            uri: Uri.parse(offer['source_url']),
            label: 'View offer source',
            icon: Icons.open_in_new,
          ),
        ],
        for (final attribution in shop['attributions'] as List)
          if (attribution['provider'] case final String provider)
            if (Uri.tryParse(attribution['providerUri'] ?? '') case final uri?
                when uri.scheme == 'https' || uri.scheme == 'http')
              SourceLink(uri: uri, label: provider, icon: Icons.open_in_new)
            else
              Text(provider),
        if (shop['maps_url'] case final String url)
          SourceLink(
            uri: Uri.parse(url),
            label: 'Open in Maps',
            icon: Icons.map_outlined,
          ),
      ],
    );
  }
}

String formatPaise(int paise) {
  final rupees = (paise ~/ 100).toString();
  final pattern = RegExp(r'(\d)(?=(\d{2})+\d{3}$|\d{3}$)');
  final grouped = rupees.replaceAllMapped(pattern, (match) => '${match[1]},');
  final fraction = (paise % 100).toString().padLeft(2, '0');
  return paise % 100 == 0 ? '₹$grouped' : '₹$grouped.$fraction';
}
