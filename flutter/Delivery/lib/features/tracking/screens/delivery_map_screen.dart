import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/navigation/route_provider.dart';
import '../../../core/sync/offline_sync_queue.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/delivery_status_badge.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import '../../deliveries/screens/delivery_details_screen.dart';
import '../../safety/screens/safety_center_screen.dart';

class DeliveryMapScreen extends StatefulWidget {
  const DeliveryMapScreen({
    super.key,
    required this.service,
    this.delivery,
    this.tileProvider,
  });

  final DeliveryService service;
  final DeliveryModel? delivery;

  /// Optional non-network tile source for controlled tests or deployments.
  final TileProvider? tileProvider;

  @override
  State<DeliveryMapScreen> createState() => _DeliveryMapScreenState();
}

class _DeliveryMapScreenState extends State<DeliveryMapScreen> {
  final MapController _mapController = MapController();
  final DeliveryRouteProvider _routeProvider = const HaversineRouteProvider();

  List<DeliveryModel> _activeDeliveries = const [];
  DeliveryModel? _selected;
  LatLng? _driverPos;
  DeliveryRouteEstimate? _routeEstimate;

  bool _loading = false;
  bool _trackingLive = false;
  int _queuedOfflineCount = 0;
  LocationQueueScope? _queueScope;
  String? _queueNotice;
  bool _hasLegacyQueue = false;
  StreamSubscription<Position>? _positionSub;
  DateTime? _lastPostedAt;

  static const LatLng _defaultCenter = LatLng(15.3694, 44.1910);

  @override
  void initState() {
    super.initState();
    _selected = widget.delivery;
    _initData();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final id = await widget.service.verifiedLocationUserId();
      if (id != null) {
        _queueScope = LocationQueueScope(
            apiBaseUrl: widget.service.locationScopeBaseUrl, userId: id);
      } else {
        _queueNotice =
            'يلزم التحقق من الحساب عبر الاتصال قبل تفعيل تسجيل المواقع.';
      }
      _hasLegacyQueue = await OfflineLocationSyncQueue.instance.hasLegacyData();
    } catch (_) {
      _queueNotice = 'تعذر التحقق من طابور المواقع على هذا الجهاز.';
    }
    if (mounted) setState(() {});
    await _refreshOfflineCount();
    if (!mounted) return;
    if (_selected == null) {
      await _loadActiveDeliveries();
    } else {
      _activeDeliveries = [_selected!];
    }
    await _recalculateRoute();
  }

  Future<bool> _scopeMatches() async {
    final scope = _queueScope;
    return scope != null &&
        await widget.service.verifiedLocationUserId() == scope.userId;
  }

  Future<void> _refreshOfflineCount() async {
    final scope = _queueScope;
    if (scope == null || !await _scopeMatches()) return;
    try {
      final items = await OfflineLocationSyncQueue.instance.pending(scope);
      if (mounted) setState(() => _queuedOfflineCount = items.length);
    } catch (_) {
      if (mounted) {
        setState(() => _queueNotice =
            'تعذر قراءة طابور المواقع بأمان؛ لم تُحذف البيانات.');
      }
    }
  }

  Future<void> _loadActiveDeliveries() async {
    setState(() => _loading = true);
    try {
      final list = await widget.service.deliveries(tab: 'active', perPage: 15);
      if (!mounted) return;
      setState(() {
        _activeDeliveries = list;
        if (list.isNotEmpty) {
          _selected ??= list.first;
        }
      });
    } catch (_) {
      // Keep map usable even if active list cannot be fetched immediately.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  LatLng? _validPoint(double? lat, double? lon) {
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) return null;
    return LatLng(lat, lon);
  }

  LatLng? _destinationPoint() =>
      _validPoint(_selected?.deliveryLatitude, _selected?.deliveryLongitude);

  LatLng? _pickupPoint() =>
      _validPoint(_selected?.pickupLatitude, _selected?.pickupLongitude);

  Future<void> _recalculateRoute() async {
    final origin = _driverPos ?? _pickupPoint();
    final destination = _destinationPoint();
    if (origin == null || destination == null) {
      if (mounted) setState(() => _routeEstimate = null);
      return;
    }
    final selectedId = _selected?.id;
    final estimate = await _routeProvider.estimateRoute(
        origin: origin, destination: destination);
    if (mounted && _selected?.id == selectedId) {
      setState(() => _routeEstimate = estimate);
    }
  }

  Future<void> _toggleLiveTracking() async {
    if (_trackingLive) {
      await _positionSub?.cancel();
      _positionSub = null;
      setState(() => _trackingLive = false);
      return;
    }

    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('اختر مهمة توصيل نشطة أولًا لبدء التتبع الحي.')),
      );
      return;
    }
    if (!await _scopeMatches()) {
      if (mounted) {
        setState(() =>
            _queueNotice = 'يلزم التحقق من الحساب الحالي قبل تسجيل المواقع.');
      }
      return;
    }
    if (!mounted) return;

    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('يرجى تفعيل صلاحية الموقع الجغرافي للتتبع الحي.')),
          );
        }
        return;
      }

      setState(() => _trackingLive = true);

      final initial = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      await _handlePositionUpdate(initial);

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).listen(_handlePositionUpdate);
    } catch (e) {
      if (mounted) {
        setState(() => _trackingLive = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تشغيل التتبع: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _handlePositionUpdate(Position pos) async {
    final latLng = LatLng(pos.latitude, pos.longitude);
    LastKnownPosition.update(pos.latitude, pos.longitude,
        accuracy: pos.accuracy);

    if (mounted) {
      setState(() => _driverPos = latLng);
      _mapController.move(latLng, 15);
    }
    await _recalculateRoute();

    final deliveryId = _selected?.id;
    if (deliveryId == null) return;

    // Rate-limit server location writes to at most 1 every 10 seconds
    final now = DateTime.now();
    if (_lastPostedAt != null &&
        now.difference(_lastPostedAt!).inSeconds < 10) {
      return;
    }
    _lastPostedAt = now;

    final scope = _queueScope;
    if (scope == null || !await _scopeMatches()) {
      if (mounted) {
        setState(
            () => _queueNotice = 'تغير الحساب؛ لم تُسجل نقطة الموقع الجديدة.');
      }
      return;
    }
    try {
      // Persist before the request, even while online. An ambiguous timeout
      // is retried with the same event ID rather than creating a duplicate.
      final count = await OfflineLocationSyncQueue.instance.enqueue(
        scope,
        deliveryId: deliveryId,
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracy:
            pos.accuracy.isFinite && pos.accuracy >= 0 && pos.accuracy <= 100000
                ? pos.accuracy
                : null,
        speed: pos.speed.isFinite && pos.speed >= 0 && pos.speed <= 300
            ? pos.speed
            : null,
        heading: pos.heading.isFinite && pos.heading >= 0 && pos.heading <= 360
            ? pos.heading
            : null,
      );
      if (mounted) {
        setState(() {
          _queuedOfflineCount = count;
          _queueNotice = null;
        });
      }
      await _flushOfflineQueue(silent: true);
    } catch (e) {
      if (mounted) {
        setState(() => _queueNotice = e is StateError
            ? e.message.toString()
            : 'تعذر حفظ نقطة الموقع الجديدة؛ تحقق من التخزين وتواصل مع الدعم.');
      }
    }
  }

  Future<void> _flushOfflineQueue({bool silent = false}) async {
    final scope = _queueScope;
    try {
      if (scope == null || !await _scopeMatches()) {
        throw StateError('تغير الحساب؛ لم تتم مزامنة المواقع.');
      }
      final flushed =
          await OfflineLocationSyncQueue.instance.flush(scope, (batch) async {
        if (!await _scopeMatches()) {
          throw StateError('تغير الحساب قبل المزامنة.');
        }
        return widget.service
            .syncLocations(batch, expectedUserId: scope.userId);
      });
      await _refreshOfflineCount();
      if (mounted) {
        setState(() => _queueNotice = _queuedOfflineCount > 0
            ? 'بعض نقاط الموقع لم يؤكدها الخادم وما زالت محفوظة للمراجعة أو المحاولة.'
            : null);
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(flushed > 0
                    ? 'أكد الخادم $flushed نقطة موقع.'
                    : 'لم يؤكد الخادم نقاطاً جديدة.')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _queueNotice =
            'تعذرت مزامنة المواقع؛ بقيت النقاط المحفوظة على الجهاز.');
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('تعذرت المزامنة؛ لم تُحذف النقاط المحفوظة.')),
          );
        }
      }
    }
  }

  Future<void> _openExternalNavSheet() async {
    final dest = _destinationPoint();
    if (dest == null) return;
    final googleUrl = ExternalNavigationLinks.googleMapsDirections(
        dest.latitude, dest.longitude);
    final osmUrl = ExternalNavigationLinks.openStreetMapDirections(
        dest.latitude, dest.longitude);

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('الملاحة الخارجية للموقع',
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'الإحداثيات: ${dest.latitude.toStringAsFixed(5)}, ${dest.longitude.toStringAsFixed(5)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              leading: const Icon(Icons.map_rounded),
              title: const Text('نسخ رابط Google Maps للاتجاهات'),
              subtitle: const Text('افتحه مباشرة في تطبيق الخرائط'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: googleUrl));
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('تم نسخ رابط اتجاهات Google Maps.')),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.public_rounded),
              title: const Text('نسخ رابط OpenStreetMap'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: osmUrl));
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم نسخ رابط OpenStreetMap.')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final dest = _destinationPoint();
    final pickup = _pickupPoint();
    final markers = <Marker>[
      if (pickup != null)
        Marker(
          point: pickup,
          width: 44,
          height: 44,
          child: const _MapPin(
              color: AppColors.lilacDeep, icon: Icons.storefront_rounded),
        ),
      if (dest != null)
        Marker(
          point: dest,
          width: 44,
          height: 44,
          child: const _MapPin(
              color: AppColors.danger, icon: Icons.location_on_rounded),
        ),
      if (_driverPos != null)
        Marker(
          point: _driverPos!,
          width: 46,
          height: 46,
          child: const _MapPin(
              color: AppColors.matteCharcoal,
              icon: Icons.local_shipping_rounded),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الخريطة والتتبع الحي'),
        actions: [
          if (_queuedOfflineCount > 0)
            IconButton(
              tooltip: 'مزامنة نقاط GPS المعلقة',
              onPressed: () => _flushOfflineQueue(),
              icon: Badge(
                label: Text('$_queuedOfflineCount'),
                child: const Icon(Icons.cloud_upload_outlined),
              ),
            ),
          IconButton(
            tooltip: 'تحديث المهام',
            onPressed: _loadActiveDeliveries,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_hasLegacyQueue || _queueNotice != null)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: Theme.of(context).colorScheme.errorContainer,
                child: Text([
                  if (_hasLegacyQueue)
                    'توجد بيانات مواقع قديمة غير منسوبة لحساب؛ لم تُرسل تلقائياً. راجع سياسة الاحتفاظ مع الدعم.',
                  if (_queueNotice != null) _queueNotice!,
                ].join('\n')),
              ),
            if (_activeDeliveries.length > 1)
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: 6),
                  itemCount: _activeDeliveries.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (_, idx) {
                    final d = _activeDeliveries[idx];
                    final selected = _selected?.id == d.id;
                    return ChoiceChip(
                      label: Text(
                          '${d.orderNumber} (${DeliveryStatusBadge.labelFor(d.status)})'),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selected = d);
                        _recalculateRoute();
                        _mapController.move(
                            _destinationPoint() ??
                                _pickupPoint() ??
                                _driverPos ??
                                _defaultCenter,
                            14);
                      },
                    );
                  },
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      // A neutral map viewport is not a delivery destination.
                      initialCenter:
                          dest ?? pickup ?? _driverPos ?? _defaultCenter,
                      initialZoom: 13.5,
                    ),
                    children: [
                      TileLayer(
                        tileProvider: widget.tileProvider,
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.aurexsafe.delivery',
                      ),
                      if (_routeEstimate != null &&
                          _routeEstimate!.polyline.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _routeEstimate!.polyline,
                              color: AppColors.lilacDeep,
                              strokeWidth: 4,
                            ),
                          ],
                        ),
                      MarkerLayer(markers: markers),
                    ],
                  ),
                  if (_loading)
                    const Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: LinearProgressIndicator(),
                    ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withOpacity(0.94),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.pillRadius),
                        border: Border.all(color: tokens.borderSubtle),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _trackingLive
                                ? Icons.gps_fixed_rounded
                                : Icons.gps_not_fixed_rounded,
                            size: 16,
                            color: _trackingLive
                                ? tokens.success
                                : tokens.mutedText,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _trackingLive
                                ? 'التتبع الحي مفعّل'
                                : 'التتبع الحي متوقف',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Bottom Control Panel
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(top: BorderSide(color: tokens.borderSubtle)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_selected != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'طلب ${_selected!.orderNumber} — ${_selected!.customerName}',
                                style: Theme.of(context).textTheme.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (_selected!.deliveryAddress != null)
                                Text(
                                  _selected!.deliveryAddress!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: tokens.mutedText),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        if (_routeEstimate != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: tokens.infoSurface,
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.pillRadius),
                            ),
                            child: Text(
                              '${_routeEstimate!.distanceKm} كم خط مستقيم',
                              style: TextStyle(
                                  color: tokens.info,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                    if (dest == null)
                      const Text(
                          'إحداثيات وجهة التسليم غير متاحة؛ الملاحة متوقفة.')
                    else if (_routeEstimate != null)
                      const Text(
                          'الخط المباشر تقريبي، وليس مسار الطرق الفعلي.'),
                    const SizedBox(height: AppSpacing.sm),
                  ] else ...[
                    Text(
                      'لا توجد مهمة نشطة محددة حاليًا — يتم عرض خريطة نطاق التشغيل.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: tokens.mutedText),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _toggleLiveTracking,
                          icon: Icon(_trackingLive
                              ? Icons.stop_circle_outlined
                              : Icons.my_location_rounded),
                          label: Text(_trackingLive
                              ? 'إيقاف التتبع'
                              : 'بدء التتبع الحي'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      OutlinedButton.icon(
                        onPressed: dest == null ? null : _openExternalNavSheet,
                        icon: const Icon(Icons.directions_rounded),
                        label: const Text('ملاحة'),
                      ),
                      if (_selected != null) ...[
                        const SizedBox(width: AppSpacing.xs),
                        IconButton.outlined(
                          tooltip: 'تفاصيل المهمة',
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DeliveryDetailsScreen(
                                service: widget.service,
                                deliveryId: _selected!.id,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.info_outline_rounded),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.pureWhite, width: 2.5),
        boxShadow: [
          BoxShadow(
              color: color.withOpacity(0.35),
              blurRadius: 8,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Icon(icon, color: AppColors.pureWhite, size: 22),
    );
  }
}
