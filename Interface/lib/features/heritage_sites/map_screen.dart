import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../screens/artifact_detail_screen.dart';
import '../../screens/artifact_list_screen.dart';
import '../beacon/beacon_service.dart';
import 'heritage_site_service.dart';

// ─── Màu dùng chung với main.dart ────────────────────────────────────────────
const Color _sage = Color(0xFF718B78);
const Color _cream = Color(0xFFF7F5EF);
const Color _softCard = Color(0xFFECEDE5);
const Color _ink = Color(0xFF26352B);
const Color _muted = Color(0xFF69716B);

/// Màn hình Bản đồ Di tích tương tác (US03, Ân W5).
/// flutter_map + OpenStreetMap, không cần API key.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _loadingLocation = true;
  bool _loadingSites = false;
  String? _locationError;
  String? _sitesError;

  Position? _currentPosition;
  List<HeritageSiteItem> _sites = [];
  HeritageSiteItem? _selectedSite;

  // US03: marker hiện vật của di tích đang chọn, vị trí lấy theo beacon trong registry.
  List<RegistryBeacon> _registry = [];
  ArtifactPoint? _selectedArtifact;

  final MapController _mapController = MapController();

  // TC-53: ô tìm kiếm di tích theo tên/địa chỉ, không phân biệt dấu.
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  /// Di tích hiển thị trên bản đồ và danh sách sau khi lọc theo ô tìm kiếm.
  List<HeritageSiteItem> get _visibleSites => _query.trim().isEmpty
      ? _sites
      : _sites.where((s) => siteMatchesQuery(s, _query)).toList();

  // Hà Nội – trung tâm mặc định khi chưa có GPS
  static const LatLng _defaultCenter = LatLng(21.0277644, 105.8354028);

  @override
  void initState() {
    super.initState();
    _initLocation();
    _loadRegistry();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Tìm kiếm (TC-53) ─────────────────────────────────────────────────────

  void _onSearchChanged(String value) {
    setState(() {
      _query = value;
      // Di tích đang chọn không còn khớp thì bỏ chọn để danh sách hiện kết quả lọc.
      if (_selectedSite != null && !siteMatchesQuery(_selectedSite!, value)) {
        _selectedSite = null;
      }
    });
  }

  void _onSearchSubmitted(String value) {
    final matches = _visibleSites;
    if (matches.length == 1) {
      _onMarkerTap(matches.first);
    }
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  // ── GPS ──────────────────────────────────────────────────────────────────

  Future<void> _initLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationError = null;
    });
    try {
      final position = await _getLocation();
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _loadingLocation = false;
      });
      await _loadNearbySites(position);
    } on _PermissionDenied {
      if (!mounted) return;
      setState(() {
        _loadingLocation = false;
        _locationError =
            'Chưa cấp quyền vị trí. Vào Cài đặt → Ứng dụng → Smart Heritage '
            '→ Quyền → Vị trí để bật.';
      });
      await _loadAllSites();
    } on _ServiceDisabled {
      if (!mounted) return;
      setState(() {
        _loadingLocation = false;
        _locationError =
            'Dịch vụ vị trí đang tắt. Hãy bật GPS trong Cài đặt điện thoại.';
      });
      await _loadAllSites();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingLocation = false;
        _locationError = 'Không lấy được vị trí: $e';
      });
      await _loadAllSites();
    }
  }

  Future<Position> _getLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _ServiceDisabled();
    }
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw const _PermissionDenied();
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );
  }

  // ── Load sites ────────────────────────────────────────────────────────────

  Future<void> _loadNearbySites(Position pos) async {
    setState(() { _loadingSites = true; _sitesError = null; });
    try {
      final list = await HeritageSiteService.getNearby(
        lat: pos.latitude, lng: pos.longitude, radius: 50,
      );
      if (!mounted) return;
      setState(() { _sites = list; _loadingSites = false; });
      _mapController.move(LatLng(pos.latitude, pos.longitude), 13);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSites = false;
        _sitesError = HeritageSiteService.describeError(e);
      });
    }
  }

  Future<void> _loadAllSites() async {
    setState(() { _loadingSites = true; _sitesError = null; });
    try {
      final list = await HeritageSiteService.getAll();
      if (!mounted) return;
      setState(() { _sites = list; _loadingSites = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSites = false;
        _sitesError = HeritageSiteService.describeError(e);
      });
    }
  }

  // ── Hiện vật trên bản đồ (US03) ───────────────────────────────────────────

  /// Lỗi tải registry chỉ làm mất marker hiện vật, không chặn bản đồ di tích.
  Future<void> _loadRegistry() async {
    try {
      final items = await BeaconService.getRegistry(forceRefresh: true);
      if (mounted) setState(() => _registry = items);
    } catch (_) {}
  }

  /// Tải lại vị trí rồi thu phóng cho thấy đủ hiện vật của di tích.
  Future<void> _showArtifacts(HeritageSiteItem site) async {
    await _loadRegistry();
    if (!mounted || _selectedSite?.id != site.id) return;
    final points = artifactPointsForSite(site, _registry);
    if (points.isEmpty) return;
    _mapController.fitCamera(CameraFit.coordinates(
      coordinates: [
        LatLng(site.latitude!, site.longitude!),
        ...points.map((p) => p.point),
      ],
      padding: const EdgeInsets.all(40),
      maxZoom: 18,
    ));
  }

  // ── Chỉ đường ─────────────────────────────────────────────────────────────

  Future<void> _openDirections(double lat, double lng, String name) async {
    // Dùng toạ độ làm điểm đến để luôn đúng vị trí. Thử tìm theo tên và địa chỉ (XDPMHDT-125)
    // từng bị Google nhận nhầm sang cửa hàng trong cùng toà nhà (Bưu điện Trung tâm).
    final googleUri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1'
        '&destination=$lat,$lng&travelmode=walking');
    final geoUri = Uri.parse(
        'geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(name)})');

    if (await canLaunchUrl(googleUri)) {
      await launchUrl(googleUri, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(geoUri)) {
      await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Không tìm thấy ứng dụng bản đồ trên thiết bị.')),
      );
    }
  }

  void _onMarkerTap(HeritageSiteItem site) {
    setState(() {
      _selectedSite = site;
      _selectedArtifact = null;
    });
    if (site.hasCoords) {
      _mapController.move(LatLng(site.latitude!, site.longitude!), 15);
      _showArtifacts(site);
    }
  }

  // ── BUILD ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Column(
          children: [
            if (_locationError != null) _buildLocationBanner(),
            _buildSearchBar(),
            Expanded(flex: 5, child: _buildMap()),
            Expanded(
              flex: 4,
              child: _selectedSite == null
                  ? _buildSiteList()
                  : _selectedArtifact == null
                      ? _buildSiteDetail(_selectedSite!)
                      : _buildArtifactDetail(_selectedSite!, _selectedArtifact!),
            ),
          ],
        ),
      ),
      floatingActionButton: _currentPosition != null
          ? FloatingActionButton.small(
              backgroundColor: _sage,
              foregroundColor: Colors.white,
              tooltip: 'Về vị trí của tôi',
              onPressed: () => _mapController.move(
                LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                14,
              ),
              child: const Icon(Icons.my_location),
            )
          : null,
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: const IconThemeData(color: _ink),
      title: const Text('Bản đồ Di tích',
          style: TextStyle(fontWeight: FontWeight.bold, color: _ink)),
      actions: [
        if (_loadingSites)
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: SizedBox(
              width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: _sage),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _pill('${_sites.length} di tích'),
          ),
        IconButton(
          icon: const Icon(Icons.refresh, color: _ink),
          tooltip: 'Làm mới',
          onPressed: () {
            _initLocation();
            _loadRegistry();
          },
        ),
      ],
    );
  }

  Widget _buildLocationBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CD),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD566)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.location_off_outlined,
              size: 18, color: Color(0xFF856404)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_locationError!,
                style: const TextStyle(fontSize: 12, color: Color(0xFF856404))),
          ),
          GestureDetector(
            onTap: _initLocation,
            child: const Text('Thử lại',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold, color: _sage)),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: TextField(
        key: const Key('map_search_field'),
        controller: _searchController,
        onChanged: _onSearchChanged,
        onSubmitted: _onSearchSubmitted,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 14, color: _ink),
        decoration: InputDecoration(
          hintText: 'Tìm di tích theo tên hoặc địa chỉ',
          hintStyle: const TextStyle(fontSize: 14, color: _muted),
          prefixIcon: const Icon(Icons.search, color: _sage),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xoá tìm kiếm',
                  icon: const Icon(Icons.close, color: _muted, size: 20),
                  onPressed: _clearSearch,
                ),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _sage, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildMap() {
    final center = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : _defaultCenter;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.07),
              blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: center,
          initialZoom: 13,
          onTap: (_, __) => setState(() {
            if (_selectedArtifact != null) {
              _selectedArtifact = null;
            } else {
              _selectedSite = null;
            }
          }),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.smartheritage.app',
            maxZoom: 19,
          ),
          if (_currentPosition != null)
            CircleLayer(circles: [
              CircleMarker(
                point: LatLng(
                    _currentPosition!.latitude, _currentPosition!.longitude),
                radius: 10,
                color: _sage.withOpacity(0.25),
                borderColor: _sage,
                borderStrokeWidth: 2,
                useRadiusInMeter: false,
              ),
            ]),
          MarkerLayer(
            markers: _visibleSites.where((s) => s.hasCoords).map((site) => Marker(
              point: LatLng(site.latitude!, site.longitude!),
              width: 44, height: 52,
              child: GestureDetector(
                onTap: () => _onMarkerTap(site),
                child: _MarkerPin(isSelected: _selectedSite?.id == site.id),
              ),
            )).toList(),
          ),
          if (_selectedSite != null)
            MarkerLayer(
              markers: artifactPointsForSite(_selectedSite!, _registry)
                  .map((artifact) => Marker(
                        point: artifact.point,
                        width: 36,
                        height: 36,
                        child: GestureDetector(
                          key: Key('artifact_marker_${artifact.artifactId}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selectedArtifact = artifact),
                          child: _ArtifactPin(
                            isSelected: _selectedArtifact?.artifactId == artifact.artifactId,
                          ),
                        ),
                      ))
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildSiteDetail(HeritageSiteItem site) {
    // Align để thẻ ôm vừa nội dung, không bị kéo giãn hết chiều cao ô bên dưới bản đồ
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05),
              blurRadius: 8, offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                  color: _sage, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.account_balance_outlined,
                  color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(site.name,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold, color: _ink),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (site.location != null)
                    Text(site.location!,
                        style: const TextStyle(fontSize: 12, color: _muted),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: _muted, size: 20),
              onPressed: () => setState(() => _selectedSite = null),
            ),
          ]),
          if (site.distanceKm != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                const Icon(Icons.near_me, size: 13, color: _sage),
                const SizedBox(width: 4),
                Text('Cách bạn ${site.distanceKm!.toStringAsFixed(1)} km',
                    style: const TextStyle(fontSize: 12, color: _sage)),
              ]),
            ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: site.hasCoords
                    ? () => _openDirections(site.latitude!, site.longitude!, site.name)
                    : null,
                icon: const Icon(Icons.directions, size: 16),
                label: const Text('Chỉ đường'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _sage,
                  side: const BorderSide(color: _sage),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ArtifactListScreen(initialLocation: site.name))),
                icon: const Icon(Icons.museum_outlined, size: 16),
                label: const Text('Xem hiện vật'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _sage,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ]),
        ],
      ),
    ));
  }

  Widget _buildArtifactDetail(HeritageSiteItem site, ArtifactPoint artifact) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(artifact.name,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold, color: _ink),
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(site.name,
                        style: const TextStyle(fontSize: 12, color: _muted),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    const Text('Vị trí tương đối theo sơ đồ beacon',
                        style: TextStyle(fontSize: 11, color: _muted)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: _muted, size: 20),
                onPressed: () => setState(() => _selectedArtifact = null),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openDirections(artifact.point.latitude,
                      artifact.point.longitude, artifact.name),
                  icon: const Icon(Icons.directions, size: 16),
                  label: const Text('Chỉ đường'),
                  style: OutlinedButton.styleFrom(foregroundColor: _sage),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ArtifactDetailScreen(
                              artifactId: artifact.artifactId))),
                  icon: const Icon(Icons.museum_outlined, size: 16),
                  label: const Text('Xem nội dung'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _sage, foregroundColor: Colors.white),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _buildSiteList() {
    if (_loadingSites) {
      return const Center(child: CircularProgressIndicator(color: _sage));
    }
    if (_sitesError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: _muted),
            const SizedBox(height: 12),
            Text(_sitesError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted, fontSize: 13)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _initLocation,
              style: ElevatedButton.styleFrom(
                  backgroundColor: _sage, foregroundColor: Colors.white),
              child: const Text('Thử lại'),
            ),
          ]),
        ),
      );
    }
    if (_sites.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.map_outlined, size: 40, color: _muted),
          const SizedBox(height: 8),
          const Text('Chưa có di tích trong khu vực này.',
              style: TextStyle(color: _muted)),
          TextButton(
            onPressed: _loadAllSites,
            child: const Text('Xem tất cả di tích',
                style: TextStyle(color: _sage)),
          ),
        ]),
      );
    }
    final visible = _visibleSites;
    if (visible.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.search_off, size: 40, color: _muted),
            const SizedBox(height: 8),
            Text('Không có di tích khớp "${_query.trim()}".',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted)),
            TextButton(
              onPressed: _clearSearch,
              child: const Text('Xoá tìm kiếm',
                  style: TextStyle(color: _sage)),
            ),
          ]),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _currentPosition != null ? 'Di tích gần bạn' : 'Danh sách di tích',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold, color: _ink),
              ),
              _pill(_query.trim().isEmpty
                  ? '${visible.length} địa điểm'
                  : '${visible.length}/${_sites.length} địa điểm'),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            itemCount: visible.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _SiteListTile(
              site: visible[i],
              isSelected: _selectedSite?.id == visible[i].id,
              onTap: () => _onMarkerTap(visible[i]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: _softCard, borderRadius: BorderRadius.circular(20)),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: _ink)),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Widgets con
// ─────────────────────────────────────────────────────────────────────────────

class _MarkerPin extends StatelessWidget {
  final bool isSelected;
  const _MarkerPin({required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: isSelected ? 26 : 20,
          height: isSelected ? 26 : 20,
          decoration: BoxDecoration(
            color: isSelected ? _sage : const Color(0xFFA45151),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.2),
                  blurRadius: 6, offset: const Offset(0, 2))
            ],
          ),
          child: Icon(Icons.account_balance_outlined,
              size: isSelected ? 13 : 10, color: Colors.white),
        ),
        Container(
          width: 2, height: 8,
          color: isSelected ? _sage : const Color(0xFFA45151),
        ),
      ],
    );
  }
}

class _ArtifactPin extends StatelessWidget {
  final bool isSelected;
  const _ArtifactPin({required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: isSelected ? 30 : 24,
        height: isSelected ? 30 : 24,
        decoration: BoxDecoration(
          color: isSelected ? _ink : const Color(0xFFB8934A),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: const Icon(Icons.museum_outlined, size: 14, color: Colors.white),
      ),
    );
  }
}

class _SiteListTile extends StatelessWidget {
  final HeritageSiteItem site;
  final bool isSelected;
  final VoidCallback onTap;

  const _SiteListTile({
    required this.site, required this.isSelected, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F0E9) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isSelected ? _sage : Colors.transparent, width: 1.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.04),
                blurRadius: 6, offset: const Offset(0, 2))
          ],
        ),
        child: Row(children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
                color: isSelected ? _sage : _softCard,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.account_balance_outlined,
                color: isSelected ? Colors.white : _sage, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(site.name,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold, color: _ink),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                if (site.location != null)
                  Text(site.location!,
                      style: const TextStyle(fontSize: 12, color: _muted),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                if (site.distanceKm != null)
                  Text('${site.distanceKm!.toStringAsFixed(1)} km',
                      style: const TextStyle(fontSize: 11, color: _sage)),
              ],
            ),
          ),
          Icon(Icons.chevron_right,
              color: isSelected ? _sage : _muted, size: 20),
        ]),
      ),
    );
  }
}

class _PermissionDenied implements Exception {
  const _PermissionDenied();
}

class _ServiceDisabled implements Exception {
  const _ServiceDisabled();
}

// ─────────────────────────────────────────────────────────────────────────────
//  Tìm kiếm không phân biệt dấu (TC-53)
// ─────────────────────────────────────────────────────────────────────────────

final Map<String, String> _vietnameseFold = () {
  const groups = <String, String>{
    'a': 'àáạảãâầấậẩẫăằắặẳẵÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴ',
    'e': 'èéẹẻẽêềếệểễÈÉẸẺẼÊỀẾỆỂỄ',
    'i': 'ìíịỉĩÌÍỊỈĨ',
    'o': 'òóọỏõôồốộổỗơờớợởỡÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠ',
    'u': 'ùúụủũưừứựửữÙÚỤỦŨƯỪỨỰỬỮ',
    'y': 'ỳýỵỷỹỲÝỴỶỸ',
    'd': 'đĐ',
  };
  final map = <String, String>{};
  groups.forEach((base, chars) {
    for (final rune in chars.runes) {
      map[String.fromCharCode(rune)] = base;
    }
  });
  return map;
}();

/// Chữ thường, bỏ dấu tiếng Việt, gộp khoảng trắng: "Văn  Miếu" → "van mieu".
String foldVietnamese(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    // Dấu tổ hợp (chuỗi dạng NFD từ một số bàn phím) → bỏ
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final ch = String.fromCharCode(rune);
    buffer.write(_vietnameseFold[ch] ?? ch.toLowerCase());
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Một hiện vật đặt được lên bản đồ.
class ArtifactPoint {
  final int artifactId;
  final String name;
  final LatLng point;

  const ArtifactPoint({
    required this.artifactId,
    required this.name,
    required this.point,
  });
}

/// Đổi vị trí beacon trên sơ đồ sang toạ độ, cùng quy ước với WebAdmin/src/pages/ibeacons.js:
/// (500, 350) = tâm di tích, 1 đơn vị = 0,5 m, posX tăng về phía Đông, posY tăng về phía Bắc.
LatLng beaconLatLng(LatLng siteCenter, double posX, double posY) {
  const metersPerUnit = 0.5;
  const metersPerDegreeLat = 111320.0;
  final metersPerDegreeLng =
      metersPerDegreeLat * math.cos(siteCenter.latitude * math.pi / 180);
  return LatLng(
    siteCenter.latitude + (posY - 350) * metersPerUnit / metersPerDegreeLat,
    siteCenter.longitude + (posX - 500) * metersPerUnit / metersPerDegreeLng,
  );
}

/// Hiện vật của [site] có beacon đã đặt vị trí; mỗi hiện vật một điểm.
List<ArtifactPoint> artifactPointsForSite(
    HeritageSiteItem site, List<RegistryBeacon> registry) {
  if (!site.hasCoords) return const [];
  final center = LatLng(site.latitude!, site.longitude!);
  final points = <int, ArtifactPoint>{};
  for (final beacon in registry) {
    final artifactId = beacon.artifactId;
    if (beacon.siteId != site.id ||
        artifactId == null ||
        beacon.posX == null ||
        beacon.posY == null) {
      continue;
    }
    points.putIfAbsent(
      artifactId,
      () => ArtifactPoint(
        artifactId: artifactId,
        name: beacon.artifactName ?? 'Hiện vật #$artifactId',
        point: beaconLatLng(center, beacon.posX!, beacon.posY!),
      ),
    );
  }
  return points.values.toList();
}

/// Cụm di tích dày nhất: các điểm cách điểm trung tâm cụm không quá [radiusKm].
/// Trang chủ dùng để thu phóng vào nơi có nhiều di tích thay vì ôm cả nước (XDPMHDT-125).
List<LatLng> densestCluster(List<LatLng> points, {double radiusKm = 50}) {
  if (points.length < 2) return points;
  const distance = Distance();
  List<LatLng> best = const [];
  for (final center in points) {
    final cluster = points
        .where((p) => distance.as(LengthUnit.Kilometer, center, p) <= radiusKm)
        .toList();
    if (cluster.length > best.length) best = cluster;
  }
  return best;
}

/// Di tích khớp khi mọi từ trong ô tìm kiếm có trong tên hoặc địa chỉ (không phân biệt dấu, hoa thường).
bool siteMatchesQuery(HeritageSiteItem site, String query) {
  final words = foldVietnamese(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = foldVietnamese('${site.name} ${site.location ?? ''}');
  return words.every(haystack.contains);
}
