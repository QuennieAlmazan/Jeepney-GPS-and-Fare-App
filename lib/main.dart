import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:jeepfare/geoapify_config.dart';
import 'package:jeepfare/geoapify_route.dart';
import 'package:jeepfare/place.dart';
import 'package:jeepfare/route_fare.dart';
import 'package:jeepfare/route_map.dart';
import 'package:jeepfare/laguna_locations.dart';
import 'package:jeepfare/trip_progress.dart';
import 'package:jeepfare/fare_repository.dart';
import 'package:jeepfare/ltfrb_fare_guides.dart';
import 'package:jeepfare/trip_history_repository.dart';

const navy = Color(0xff082b55);
const blue = Color(0xff1677ff);
const canvas = Color(0xfff4f7fb);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    try {
      await TripHistoryRepository.initialize(supabaseUrl, supabaseAnonKey);
    } catch (error) {
      debugPrint('[JeepFare][History] Supabase initialization failed: $error');
    }
  }
  runApp(const JeepFareApp());
}

class JeepFareApp extends StatefulWidget {
  const JeepFareApp({super.key, this.initialPage = 'splash'});
  final String initialPage;
  @override
  State<JeepFareApp> createState() => _JeepFareAppState();
}

class _JeepFareAppState extends State<JeepFareApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  String page = 'splash', passenger = 'Regular', origin = '', destination = '';
  JeepneyType selectedJeepneyType = JeepneyType.traditional;
  int guideBoardingKilometer = 0;
  int guideDestinationKilometer = 34;
  String? guideSelectedDirectionId;
  Place? from, to;
  GeoapifyRoute? roadRoute;
  List<GeoapifyRoute> routeAlternatives = const [];
  int selectedRouteIndex = 0;
  Place? currentLocation;
  Place? gpsRegionPlace;
  bool gpsOriginInLaguna = false;
  StreamSubscription<Position>? positionSubscription;
  TripProgressTracker? progressTracker;
  TripProgress? tripProgress;
  bool tripTracking = false;
  bool profileNotificationsEnabled = true;
  bool profileLoading = true;
  String? profileError;
  String profilePhotoUrl = '';
  String profilePhotoBase64 = '';
  ImageProvider? profileImageProvider;
  bool profileNotificationsConfigured = false;
  List<Map<String, dynamic>> savedPlaces = [];
  late final Future<PackageInfo?> _appInfoFuture = _loadAppInfo();

  String? locationMessage;
  bool routeLoading = false;
  String? routeError;
  final nameController = TextEditingController();
  DateTime _clockNow = DateTime.now();
  Timer? _clockTimer;
  List<Map<String, dynamic>> tripHistory = [];
  String historyFilter = 'All trips';
  String historyQuery = '';
  bool historySearchOpen = false;
  bool tripHistoryLoading = false;
  String? tripHistoryError;
  final tripHistoryRepository = TripHistoryRepository();

  Future<void> _loadSavedProfileAndHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString('jeepfare-full-name') ?? '';
    profileNotificationsEnabled =
        prefs.getBool('jeepfare-notifications-enabled') ?? false;
    profileNotificationsConfigured =
        prefs.containsKey('jeepfare-notifications-enabled');
    passenger = prefs.getString('jeepfare-default-passenger') ?? passenger;
    profilePhotoUrl = prefs.getString('jeepfare-profile-photo-url') ?? '';
    profilePhotoBase64 = prefs.getString('jeepfare-profile-photo') ?? '';
    _refreshProfileImageProvider();
    try {
      tripHistory = await tripHistoryRepository.load();
      final places =
          jsonDecode(prefs.getString('jeepfare-saved-places') ?? '[]');
      if (places is List) {
        savedPlaces = places
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (error) {
      tripHistoryError =
          'Could not load trip history. Check your connection and try again.';
      profileError = 'Could not load all profile information.';
      debugPrint('[JeepFare][Profile/History] Initial load failed: $error');
    }
    if (!mounted) {
      return;
    }
    setState(() {
      if (savedName.isNotEmpty) nameController.text = savedName;
      profileLoading = false;
    });
  }

  Future<void> _loadTripHistory({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        tripHistoryLoading = true;
        tripHistoryError = null;
      });
    }
    try {
      final rows = await tripHistoryRepository.load();
      if (!mounted) {
        return;
      }
      setState(() {
        tripHistory = rows;
        tripHistoryLoading = false;
        tripHistoryError = null;
      });
    } catch (error) {
      debugPrint('[JeepFare][History] History load failed: $error');
      if (!mounted) return;
      setState(() {
        tripHistoryLoading = false;
        tripHistoryError =
            'Could not load saved history. Check your connection and retry.';
      });
    }
  }

  Future<void> _savePassengerPreference(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jeepfare-default-passenger', value);
    if (mounted) setState(() => passenger = value);
  }

  void _refreshProfileImageProvider() {
    if (profilePhotoBase64.isNotEmpty) {
      try {
        profileImageProvider = MemoryImage(base64Decode(profilePhotoBase64));
        return;
      } catch (error) {
        debugPrint('[JeepFare][Profile] Invalid saved photo: $error');
      }
    }
    profileImageProvider =
        profilePhotoUrl.isNotEmpty ? NetworkImage(profilePhotoUrl) : null;
  }

  void _handleProfileImageError() {
    if (!mounted) return;
    setState(() {
      profilePhotoBase64 = '';
      profilePhotoUrl = '';
      profileImageProvider = null;
    });
  }

  Future<void> _savePlaceToProfile(Place? place) async {
    if (place == null) return;
    final alreadySaved = savedPlaces.any((item) =>
        item['id']?.toString() == place.id.toString() ||
        (item['lat']?.toString() == place.lat &&
            item['lon']?.toString() == place.lon));
    if (alreadySaved) {
      _showProfileMessage(
          'Already saved', '${place.label} is in your saved places.');
      return;
    }
    final savedPlace = <String, dynamic>{
      'id': place.id,
      'label': place.label,
      'lat': place.lat,
      'lon': place.lon,
      'municipality': place.municipality,
      'county': place.county,
      'state': place.state,
      'countryCode': place.countryCode,
    };
    final updatedPlaces = [...savedPlaces, savedPlace];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('jeepfare-saved-places', jsonEncode(updatedPlaces));
      if (!mounted) return;
      setState(() => savedPlaces = updatedPlaces);
      ScaffoldMessenger.of(_navigatorKey.currentContext ?? context)
          .showSnackBar(
        const SnackBar(content: Text('Place saved to your profile.')),
      );
    } catch (error) {
      debugPrint('[JeepFare][Profile] Could not save place: $error');
      if (mounted) {
        _showProfileMessage('Could not save place',
            'Please try again. Your other profile information is safe.');
      }
    }
  }

  Future<void> _removeSavedPlace(Map<String, dynamic> place) async {
    final updatedPlaces = savedPlaces
        .where((item) => item['id']?.toString() != place['id']?.toString())
        .toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('jeepfare-saved-places', jsonEncode(updatedPlaces));
      if (mounted) setState(() => savedPlaces = updatedPlaces);
    } catch (error) {
      debugPrint('[JeepFare][Profile] Could not remove saved place: $error');
      if (mounted) {
        _showProfileMessage('Could not remove place', 'Please try again.');
      }
    }
  }

  void _useSavedPlace(Map<String, dynamic> savedPlace,
      {required bool asOrigin}) {
    final place = Place(
      id: int.tryParse(savedPlace['id']?.toString() ?? '') ?? 0,
      label: savedPlace['label']?.toString() ?? 'Saved place',
      lat: savedPlace['lat']?.toString() ?? '',
      lon: savedPlace['lon']?.toString() ?? '',
      municipality: savedPlace['municipality']?.toString() ?? '',
      county: savedPlace['county']?.toString() ?? '',
      state: savedPlace['state']?.toString() ?? '',
      countryCode: savedPlace['countryCode']?.toString() ?? '',
    );
    setState(() {
      if (asOrigin) {
        from = place;
        origin = place.label;
      } else {
        to = place;
        destination = place.label;
      }
      page = 'planner';
    });
  }

  Future<void> _editProfile() async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: _navigatorKey.currentContext ?? context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditProfileSheet(
        initialName: nameController.text,
        initialPhotoBase64: profilePhotoBase64,
      ),
    );
    if (result == null) return;
    final name = result['name'] ?? '';
    if (name.trim().length < 3) {
      if (mounted) {
        _showProfileMessage('Name not saved',
            'Enter at least 3 characters for your display name.');
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jeepfare-full-name', name.trim());
    final photo = result['photo'] ?? '';
    if (photo.isEmpty) {
      await prefs.remove('jeepfare-profile-photo');
    } else {
      await prefs.setString('jeepfare-profile-photo', photo);
    }
    if (mounted) {
      setState(() {
        nameController.text = name.trim();
        profilePhotoBase64 = photo;
        _refreshProfileImageProvider();
      });
    }
  }

  Future<void> _logout() async {
    final hasAccount = TripHistoryRepository.currentUserId != null;
    final confirmed = await showDialog<bool>(
      context: _navigatorKey.currentContext ?? context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(hasAccount
            ? 'You will be signed out of your account. Saved trip history will remain stored.'
            : 'This app uses a local profile with no active sign-in session. Logging out will clear this device profile; trip history will remain saved.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await TripHistoryRepository.signOut();
    } catch (error) {
      debugPrint('[JeepFare][Profile] Sign out failed: $error');
      if (mounted) {
        _showProfileMessage(
            'Could not log out', 'Please check your connection and try again.');
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jeepfare-full-name');
    if (!mounted) return;
    setState(() {
      nameController.clear();
      page = 'profile-setup';
    });
  }

  @override
  void initState() {
    super.initState();
    page = widget.initialPage;
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _clockNow = DateTime.now());
    });
    _loadSavedProfileAndHistory();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Android may return from system Location settings with the app's cached
      // service state stale. Refresh it when the app becomes active again.
      _refreshLocationStatus();
    }
  }

  Future<void> _refreshLocationStatus() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();
      debugPrint(
        '[JeepFare][Location] resumed: servicesEnabled=$enabled, '
        'permission=$permission, precise=${permission == LocationPermission.whileInUse || permission == LocationPermission.always}',
      );
    } catch (error, stackTrace) {
      debugPrint(
          '[JeepFare][Location] status refresh failed: $error\n$stackTrace');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    positionSubscription?.cancel();
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'JeepFare',
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', 'US')],
      theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: canvas,
          colorScheme: ColorScheme.fromSeed(seedColor: blue),
          fontFamily: 'Arial'),
      home: LayoutBuilder(builder: (context, c) {
        final iosWeb =
            kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: iosWeb ? c.maxWidth : 0,
                maxWidth: c.maxWidth > 650 && !iosWeb
                    ? 430
                    : iosWeb
                        ? c.maxWidth
                        : double.infinity,
                maxHeight: c.maxHeight,
              ),
              child: Container(color: Colors.white, child: _screen()),
            ),
          ),
        );
      }));
  Future<void> _findRoute() async {
    if (routeLoading) return;
    if (from == null || to == null) return;
    if (!from!.isLagunaPlace || !to!.isLagunaPlace) {
      setState(() {
        page = 'routes';
        routeError =
            'JeepFARE currently supports routes within Laguna only. Choose both locations from Laguna search results.';
        routeLoading = false;
        roadRoute = null;
        routeAlternatives = const [];
      });
      return;
    }
    if (geoapifyApiKey.isEmpty || geoapifyApiKey == 'YOUR_GEOAPIFY_API_KEY') {
      setState(() {
        page = 'planner';
        routeLoading = false;
        routeError = null;
        locationMessage =
            'Map services are not configured. Add GEOAPIFY_API_KEY to .env.local and restart with scripts/run_jeepfare.ps1.';
      });
      return;
    }
    setState(() {
      origin = from!.label;
      destination = to!.label;
      page = 'routes';
      routeLoading = true;
      routeError = null;
      roadRoute = null;
      routeAlternatives = const [];
      selectedRouteIndex = 0;
    });
    try {
      final result = await GeoapifyRouteService.fetch(from!, to!);
      if (!mounted) return;
      setState(() {
        roadRoute = result;
        routeAlternatives =
            result.alternatives.isEmpty ? [result] : result.alternatives;
        selectedRouteIndex = 0;
        routeLoading = false;
        progressTracker = TripProgressTracker(result.points, _latLng(to!));
        tripProgress = null;
      });
      final quote = _fareQuoteFor(selectedJeepneyType);
      final fare = quote?.fareFor(passenger);
      final route = roadRoute!;
      final historySavedToDatabase = await tripHistoryRepository.save({
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'from': from!.label,
        'to': to!.label,
        'searchedAt': DateTime.now().toIso8601String(),
        'distanceKm': route.distanceKm,
        'durationMinutes': route.durationMinutes,
        'farePhp': fare,
        'vehicleType': selectedJeepneyType.name,
        'fareType': passenger,
        'fareBreakdown': quote?.fares,
        'routeGeometry': route.points
            .map((point) => [point.longitude, point.latitude])
            .toList(),
        'originLat': double.tryParse(from!.lat),
        'originLon': double.tryParse(from!.lon),
        'destinationLat': double.tryParse(to!.lat),
        'destinationLon': double.tryParse(to!.lon),
        'saved': false,
      });
      await _loadTripHistory(showLoading: false);
      if (!historySavedToDatabase &&
          TripHistoryRepository.backendConfigured &&
          TripHistoryRepository.currentUserId != null &&
          mounted) {
        setState(() => tripHistoryError =
            'This trip is saved on this device and will sync when the database is reachable.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        routeLoading = false;
        routeError = e.toString().replaceFirst('Exception: ', '');
        roadRoute = null;
        routeAlternatives = const [];
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      // On iOS Safari, let the browser's geolocation call own the permission
      // prompt. The plugin's separate service/permission probes can return a
      // null platform value in standalone web app mode.
      var preciseLocation = kIsWeb;
      if (!kIsWeb) {
        var permission = await Geolocator.checkPermission();
        debugPrint('[JeepFare][Location] checkPermission=$permission');
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          debugPrint('[JeepFare][Location] requestPermission=$permission');
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          debugPrint('[JeepFare][Location] permission denied: $permission');
          if (!mounted) return;
          setState(() => locationMessage =
              permission == LocationPermission.deniedForever
                  ? 'Location permission is blocked. Allow it in JeepFare app settings to use GPS.'
                  : 'Location permission was denied. Allow location access to use GPS.');
          return;
        }

        final servicesEnabled = await Geolocator.isLocationServiceEnabled();
        debugPrint(
            '[JeepFare][Location] servicesEnabled=$servicesEnabled, permission=$permission');
        if (!servicesEnabled) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          if (!await Geolocator.isLocationServiceEnabled()) {
            if (!mounted) return;
            setState(() => locationMessage =
                'Location services are disabled. Turn on Location in device settings and try again.');
            return;
          }
        }
        preciseLocation = permission == LocationPermission.whileInUse ||
            permission == LocationPermission.always;
      }
      debugPrint(
          '[JeepFare][Location] preciseLocationGranted=$preciseLocation');
      if (!preciseLocation) {
        debugPrint('[JeepFare][Location] approximate location permission only');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      debugPrint(
        '[JeepFare][Location] position: latitude=${position.latitude}, '
        'longitude=${position.longitude}, accuracy=${position.accuracy}m',
      );
      if (position.accuracy <= 0 || position.accuracy > 200) {
        throw const FormatException('GPS accuracy is too low.');
      }
      gpsRegionPlace = await _reverseGeocodePosition(position);
      gpsOriginInLaguna = gpsRegionPlace?.isLagunaPlace ?? false;
      _acceptPosition(position);
      if (!gpsOriginInLaguna && mounted) {
        setState(() => locationMessage =
            'GPS is outside Laguna or could not be matched to Laguna. Search for a start location in Laguna.');
      }
      await positionSubscription?.cancel();
      positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
          timeLimit: Duration(seconds: 25),
        ),
      ).listen(
        _acceptPosition,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint(
              '[JeepFare][Location] position stream failed: $error\n$stackTrace');
          if (mounted) {
            setState(() => locationMessage =
                'GPS signal was interrupted. The last location is still shown.');
          }
        },
      );
      if (tripTracking && mounted) {
        setState(() => locationMessage =
            'Tracking this device only; this does not identify the jeepney.');
      }
    } on TimeoutException catch (error, stackTrace) {
      debugPrint(
          '[JeepFare][Location] position timed out: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => locationMessage =
          'GPS location timed out. Move somewhere with a clearer GPS signal and retry.');
    } on LocationServiceDisabledException catch (error, stackTrace) {
      debugPrint(
          '[JeepFare][Location] service disabled during position request: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => locationMessage =
          'Location services were turned off. Turn on Location in Android settings and retry.');
    } on PermissionDeniedException catch (error, stackTrace) {
      debugPrint('[JeepFare][Location] permission error: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => locationMessage =
          'Location permission is unavailable. Allow precise location for JeepFare in Android app settings.');
    } on GeoapifyRequestException catch (error) {
      debugPrint('[JeepFare][Location] reverse geocoding failed: $error');
      if (!mounted) return;
      setState(() => locationMessage = error.message);
    } catch (error, stackTrace) {
      debugPrint('[JeepFare][Location] failed: $error\n$stackTrace');
      if (!mounted) return;
      final message = error is FormatException
          ? 'GPS accuracy is too low right now. Please retry in a clearer location.'
          : kIsWeb
              ? 'Safari could not read your location. Allow location access for jeepfare.vercel.app in Safari, turn on iPhone Location Services, then try again.'
              : 'Could not get your GPS location: $error';
      setState(() => locationMessage = message);
    }
  }

  Future<Place?> _reverseGeocodePosition(Position position) async {
    if (geoapifyApiKey.isEmpty) {
      throw const GeoapifyRequestException(
          'Geoapify is not configured. Set GEOAPIFY_API_KEY before using Laguna GPS lookup.');
    }
    final uri = Uri.https('api.geoapify.com', '/v1/geocode/reverse', {
      'lat': position.latitude.toString(),
      'lon': position.longitude.toString(),
      'format': 'json',
      'apiKey': geoapifyApiKey,
    });
    late final http.Response response;
    try {
      response = await http.get(uri).timeout(const Duration(seconds: 15));
    } on Exception {
      throw const GeoapifyRequestException(
          'Could not confirm whether the GPS location is in Laguna. Search a Laguna location instead.');
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const GeoapifyRequestException(
          'Geoapify rejected the key for Reverse Geocoding. Enable that API or search a Laguna location manually.');
    }
    if (response.statusCode == 429) {
      throw const GeoapifyRequestException(
          'Geoapify quota reached while checking the GPS area. Search a Laguna location manually.');
    }
    if (response.statusCode != 200) {
      throw GeoapifyRequestException(
          'Geoapify Reverse Geocoding returned HTTP ${response.statusCode}.');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final results = body['results'] as List<dynamic>? ?? const [];
    if (results.isEmpty || results.first is! Map<String, dynamic>) return null;
    return Place.fromJson(results.first as Map<String, dynamic>);
  }

  LatLng _latLng(Place place) => LatLng(
        double.parse(place.lat),
        double.parse(place.lon),
      );

  void _acceptPosition(Position position) {
    if (!mounted ||
        position.accuracy <= 0 ||
        position.accuracy > 200 ||
        (tripTracking &&
            position.accuracy > TripProgressTracker.maximumAccuracyMeters)) {
      return;
    }
    final progress = tripTracking ? progressTracker?.update(position) : null;
    final place = Place(
      id: 0,
      label: gpsRegionPlace?.municipality.isNotEmpty == true
          ? '${gpsRegionPlace!.municipality}, Laguna'
          : 'My current location',
      lat: position.latitude.toString(),
      lon: position.longitude.toString(),
      municipality: gpsRegionPlace?.municipality ?? '',
      county: gpsRegionPlace?.county ?? '',
      state: gpsRegionPlace?.state ?? '',
      countryCode: gpsRegionPlace?.countryCode ?? '',
    );
    setState(() {
      currentLocation = place;
      if (from == null && gpsOriginInLaguna) {
        from = place;
        origin = place.label;
      }
      if (progress != null) tripProgress = progress;
      locationMessage = gpsOriginInLaguna
          ? null
          : 'GPS is outside Laguna or could not be matched to Laguna. Search for a start location in Laguna.';
    });
  }

  Future<void> _toggleTripTracking() async {
    if (tripTracking) {
      await positionSubscription?.cancel();
      if (!mounted) return;
      setState(() {
        tripTracking = false;
        locationMessage = 'Trip progress tracking stopped.';
      });
      return;
    }
    if (roadRoute == null || to == null) return;
    progressTracker = TripProgressTracker(roadRoute!.points, _latLng(to!));
    setState(() {
      tripTracking = true;
      tripProgress = null;
    });
    await _useCurrentLocation();
  }

  Widget _screen() {
    switch (page) {
      case 'splash':
        return _splash();
      case 'onboarding':
        return _onboarding();
      case 'profile-setup':
        return _setup();
      case 'location-setup':
        return _locationSetup();
      case 'home':
      case 'routes':
      case 'history':
      case 'profile':
        return _mainTabs();
      case 'planner':
        return _planner();
      case 'fare':
        return _fare();
      case 'summary':
        return _summary();
      default:
        return _home();
    }
  }

  Widget _mainTabs() {
    const tabPages = ['home', 'routes', 'history', 'profile'];
    Widget tab(String route, WidgetBuilder builder) => KeyedSubtree(
          key: ValueKey('$route-tab'),
          child: _PersistentTab(
            active: page == route,
            builder: builder,
          ),
        );
    return Column(
      children: [
        Expanded(
          child: IndexedStack(
            index: tabPages.indexOf(page),
            children: [
              tab('home', (_) => _home()),
              tab('routes', (_) => _routes()),
              tab('history', (_) => _history()),
              tab('profile', (_) => _profile()),
            ],
          ),
        ),
        // Keep one live navigation bar outside the retained tab subtrees.
        // Duplicating InkWells in each Offstage tab leaves active ink features
        // attached to deactivated Material ancestors during save-sheet updates.
        _nav(),
      ],
    );
  }

  Widget _header(String title, {VoidCallback? back}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(children: [
        IconButton(
            onPressed: back ?? () => setState(() => page = 'home'),
            icon: const Icon(Icons.arrow_back, color: navy)),
        Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: navy, fontSize: 16, fontWeight: FontWeight.w800))),
        const SizedBox(width: 48)
      ]));
  // Kept as a no-op because screens still call this legacy slot. The mock
  // mobile status bar was removed from the UI.
  Widget _status({bool light = false}) => const SizedBox.shrink();

  Widget _primary(String text, VoidCallback? action, {bool disabled = false}) =>
      SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
              onPressed: disabled ? null : action,
              style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xffcbd8e7),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17)),
                  elevation: 0),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 9),
                const Icon(Icons.arrow_forward, size: 19)
              ])));
  Widget _splash() => LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxHeight < 650;
        return Container(
          color: const Color(0xff1260ae),
          child: SafeArea(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        SizedBox(height: compact ? 5 : 20),
                        Image.asset('assets/jeep-fare.png',
                            height: compact ? 185 : 245, fit: BoxFit.contain),
                        const Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: 'Jeep',
                                  style: TextStyle(color: Colors.white)),
                              TextSpan(
                                  text: 'Fare',
                                  style: TextStyle(color: Color(0xffffd64a))),
                            ]),
                            style: TextStyle(
                                fontSize: 36, fontWeight: FontWeight.w900)),
                        const Text(
                            'A GPS-Based Mobile Application for\nReal-Time Jeepney Fare Calculation',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                height: 1.5,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 20),
                        IconButton(
                            onPressed: () =>
                                setState(() => page = 'onboarding'),
                            style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: blue,
                                fixedSize: const Size(58, 58)),
                            icon: const Icon(Icons.arrow_forward, size: 24)),
                        SizedBox(height: compact ? 2 : 12),
                      ]),
                ),
              ),
            ),
          ),
        );
      });

  Widget _onboarding() => LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxHeight < 700;
        return SafeArea(
            child: Column(children: [
          Expanded(
              child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(22, compact ? 12 : 28, 22, 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: compact ? 4 : 12),
                        ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: AspectRatio(
                                aspectRatio: 1.42,
                                child: Image.asset('assets/map.png',
                                    fit: BoxFit.cover))),
                        SizedBox(height: compact ? 22 : 34),
                        const Text('S M A R T   C O M M U T E S',
                            style: TextStyle(
                                color: blue,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                                letterSpacing: 1.5)),
                        const SizedBox(height: 10),
                        const Text('Know your fare\nbefore you ride.',
                            style: TextStyle(
                                fontSize: 29,
                                height: 1.12,
                                color: Colors.black,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 13),
                        const Text(
                            'Get accurate jeepney fares, explore trusted routes, and travel LAGUNA with confidence.',
                            style: TextStyle(
                                color: Color(0xff71829a),
                                height: 1.5,
                                fontSize: 14)),
                      ]))),
          Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(children: [
                SizedBox(
                    width: double.infinity,
                    child: _primary('Get Started',
                        () => setState(() => page = 'profile-setup'))),
                TextButton(
                    onPressed: () => setState(() => page = 'profile-setup'),
                    child: const Text('Skip',
                        style: TextStyle(color: Color(0xff71829a)))),
              ])),
        ]));
      });

  Widget _setup() => LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxHeight < 720;
        final narrow = constraints.maxWidth < 380;
        return SafeArea(
            child: Column(children: [
          Expanded(
              child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                      narrow ? 22 : 28, compact ? 22 : 34,
                      narrow ? 22 : 28, 24),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: compact ? 0 : 6),
                        Center(
                            child: Image.asset('assets/jeep-fare.png',
                                height: compact ? 92 : 126,
                                fit: BoxFit.contain)),
                        SizedBox(height: compact ? 14 : 20),
                        const Text("LET'S GET TO KNOW YOU",
                            style: TextStyle(
                                color: blue,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2.0)),
                        const SizedBox(height: 12),
                        Text('Enter your full name.',
                            style: TextStyle(
                                fontSize: narrow ? 29 : 32,
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                                height: 1.1)),
                        const SizedBox(height: 8),
                        const Text(
                            "We'll use your name to personalize your JeepFare experience.",
                            style: TextStyle(
                                color: Color(0xff9299a3),
                                fontSize: 14,
                                height: 1.45)),
                        const SizedBox(height: 22),
                        TextField(
                            controller: nameController,
                            onChanged: (_) => setState(() {}),
                            decoration: _input(
                                'e.g., Alex Reyes', Icons.person_outline),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.name]),
                      ]))),
          Padding(
              padding: EdgeInsets.fromLTRB(narrow ? 22 : 28, 8,
                  narrow ? 22 : 28, compact ? 12 : 20),
              child: _primary('Continue', () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(
                    'jeepfare-full-name', nameController.text.trim());
                if (mounted) setState(() => page = 'location-setup');
              }, disabled: nameController.text.trim().length < 3)),
        ]));
      });

  Widget _locationSetup() => LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxHeight < 700;
        return SafeArea(
            child: Column(children: [
          Expanded(
              child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(24, compact ? 12 : 30, 24, 20),
                  child: Column(children: [
                    SizedBox(height: compact ? 0 : 8),
                    Icon(Icons.add_location_alt_rounded,
                        size: compact ? 52 : 64, color: blue),
                    const SizedBox(height: 10),
                    const Text('Find your way\naround LAGUNA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 25,
                            height: 1.08,
                            color: Colors.black,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 9),
                    const Text(
                        'Use your location to find nearby jeepney routes and calculate your fare.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Color(0xff71829a),
                            fontSize: 13,
                            height: 1.45)),
                    SizedBox(height: compact ? 18 : 24),
                    ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                            height: compact ? 150 : 190,
                            child: const LagunaHomeMap(height: 190))),
                    if (locationMessage != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(locationMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.deepOrange, fontSize: 11))),
                  ]))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
            child: Column(
              children: <Widget>[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await _useCurrentLocation();
                      if (!mounted) return;
                      if (currentLocation != null) {
                        setState(() => page = 'home');
                      }
                    },
                    icon: const Icon(Icons.my_location),
                    label: const Text('Use my location'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => page = 'planner'),
                  child: const Text(
                    'Choose location manually',
                    style: TextStyle(color: Color(0xff71829a)),
                  ),
                ),
              ],
            ),
          ),
        ]));
      });

  InputDecoration _input(String hint, IconData icon) => InputDecoration(
      prefixIcon: Icon(icon, color: blue),
      hintText: hint,
      filled: true,
      fillColor: const Color(0xfffafdff),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xffdce5ee))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xffdce5ee))));
  Widget _nav() => Container(
      height: 74,
      decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xffedf1f5)))),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _navItem('Home', Icons.home_outlined, 'home'),
        _navItem('Routes', Icons.directions_bus_outlined, 'routes'),
        _navItem('History', Icons.history, 'history'),
        _navItem('Profile', Icons.person_outline, 'profile')
      ]));
  Widget _navItem(String label, IconData icon, String target) => InkWell(
      onTap: () {
        setState(() => page = target);
        if (target == 'history') _loadTripHistory();
      },
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: page == target ? blue : const Color(0xffa3afbb)),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: page == target ? blue : const Color(0xffa3afbb)))
      ]));
  Widget _map({double height = 190}) => LagunaHomeMap(
        height: height,
        currentLocation: currentLocation,
        destination: to,
        onUseCurrentLocation: _useCurrentLocation,
      );
  Widget _homeSelectedRoute() {
    final route = roadRoute;
    if (route == null) return const SizedBox.shrink();
    final quote = _fareQuoteFor(selectedJeepneyType);
    final fare = quote?.fareFor(passenger);
    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Icon(Icons.route, color: blue, size: 18),
          const SizedBox(width: 8),
          const Expanded(
              child: Text('YOUR SELECTED LAGUNA ROUTE',
                  style: TextStyle(
                      color: navy, fontSize: 10, fontWeight: FontWeight.w900))),
          TextButton(
              onPressed: () => setState(() => page = 'routes'),
              child: const Text('View route', style: TextStyle(fontSize: 10)))
        ]),
        _tripLine('FROM', origin, blue),
        const Divider(height: 18),
        _tripLine('TO', destination, navy),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: _metric(
                  tripTracking && tripProgress != null
                      ? 'DISTANCE LEFT'
                      : 'ROUTE DISTANCE',
                  '${(tripTracking && tripProgress != null ? tripProgress!.remainingKm : route.distanceKm).toStringAsFixed(1)} km',
                  Icons.route)),
          const SizedBox(width: 8),
          Expanded(
              child: _metric(
                  tripTracking ? 'TIME LEFT' : 'ESTIMATED TIME',
                  tripTracking
                      ? tripProgress?.estimatedMinutesRemaining == null
                          ? 'Calculating…'
                          : '${tripProgress!.estimatedMinutesRemaining} min'
                      : '${route.durationMinutes} min',
                  Icons.schedule)),
        ]),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: const Color(0xffeef5ff),
              borderRadius: BorderRadius.circular(13)),
          child: Row(children: [
            const Icon(Icons.payments_outlined, color: blue, size: 19),
            const SizedBox(width: 9),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(
                      'ESTIMATED FARE · ${selectedJeepneyType.shortLabel.toUpperCase()}',
                      style: const TextStyle(
                          color: Colors.blueGrey,
                          fontSize: 8,
                          fontWeight: FontWeight.w800)),
                  Text(
                      fare == null
                          ? 'Not available'
                          : '₱${fare.toStringAsFixed(2)} · $passenger',
                      style: const TextStyle(
                          color: navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w900)),
                ])),
            TextButton(
                onPressed: () => setState(() => page = 'fare'),
                child: const Text('Details', style: TextStyle(fontSize: 10)))
          ]),
        ),
        const SizedBox(height: 7),
        Text(route.label,
            style: const TextStyle(color: Colors.blueGrey, fontSize: 9)),
      ],
    ));
  }

  Widget _home() => Column(children: [
        _status(light: true),
        Expanded(
            child: SingleChildScrollView(
                child: Column(children: [
          Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [navy, Color(0xff0a559f)]),
                  borderRadius:
                      BorderRadius.vertical(bottom: Radius.circular(28))),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      CircleAvatar(
                          backgroundColor: Colors.white,
                          backgroundImage: profileImageProvider,
                          onBackgroundImageError: profileImageProvider != null
                              ? (_, __) => _handleProfileImageError()
                              : null,
                          child: profileImageProvider == null
                              ? Text(_initials,
                                  style: const TextStyle(
                                      color: navy, fontWeight: FontWeight.w800))
                              : null),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Hi, $_homeGreetingName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800))),
                      const SizedBox(width: 10),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(_homeDateLabel,
                                style: const TextStyle(
                                    color: Color(0xff91b9df),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700)),
                            Text(_homeTimeLabel,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800))
                          ])
                    ]),
                    const SizedBox(height: 20),
                    const Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'Where are you going\n'),
                          TextSpan(
                              text: 'today?',
                              style: TextStyle(color: Color(0xff65bdff)))
                        ]),
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 27,
                            height: 1.15)),
                    const SizedBox(height: 18),
                    Row(children: [
                      const Icon(Icons.my_location, color: Color(0xff72c5ff)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            const Text('YOUR CURRENT LOCATION',
                                style: TextStyle(
                                    color: Color(0xff77a7d1),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800)),
                            Text(currentLocation?.label ?? 'Location not set',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700))
                          ])),
                      TextButton(
                          onPressed: _useCurrentLocation,
                          child: const Text('USE GPS',
                              style: TextStyle(
                                  color: Color(0xff8bd0ff),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800)))
                    ]),
                    if (locationMessage != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(locationMessage!,
                              style: const TextStyle(
                                  color: Color(0xffffdf9a), fontSize: 10))),
                    const SizedBox(height: 14),
                    InkWell(
                        onTap: () => setState(() => page = 'planner'),
                        child: Container(
                            height: 60,
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: const [
                                  BoxShadow(
                                      color: Color(0x3300183b), blurRadius: 18)
                                ]),
                            child: const Row(children: [
                              CircleAvatar(
                                  backgroundColor: blue,
                                  child:
                                      Icon(Icons.search, color: Colors.white)),
                              SizedBox(width: 12),
                              Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('DESTINATION',
                                        style: TextStyle(
                                            color: Color(0xffa2afbc),
                                            fontSize: 8,
                                            fontWeight: FontWeight.w800)),
                                    Text('Where do you want to go?',
                                        style: TextStyle(
                                            color: navy,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700))
                                  ]),
                              Spacer(),
                              Icon(Icons.arrow_forward, color: blue)
                            ])))
                  ])),
          const SizedBox(height: 2),
          if (roadRoute != null) ...[
            RouteMapWidget(
                origin: from!,
                destination: to!,
                route: roadRoute,
                loading: false,
                alternatives: routeAlternatives,
                selectedRouteIndex: selectedRouteIndex,
                currentLocation: currentLocation,
                progressPosition: tripProgress?.snappedPosition,
                remainingDistanceKm: tripProgress?.remainingKm,
                remainingMinutes: tripProgress?.estimatedMinutesRemaining,
                isTracking: tripTracking,
                onRecenter: _useCurrentLocation),
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _homeSelectedRoute()),
          ] else ...[
            _map(),
          ],
          Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Recent destinations',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, color: navy)),
                    const SizedBox(height: 10),
                    _recent('Search a place in Laguna', Icons.search),
                    _recent('Plan a jeepney trip', Icons.directions_bus)
                  ]))
        ]))),
      ]);

  String get _homeGreetingName {
    final name = nameController.text.trim();
    if (name.isEmpty) return 'commuter';
    return name.split(RegExp(r'\s+')).first;
  }

  String get _homeDateLabel {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${weekdays[_clockNow.weekday - 1]}, ${months[_clockNow.month - 1]} ${_clockNow.day}';
  }

  String get _homeTimeLabel {
    final hour = _clockNow.hour % 12 == 0 ? 12 : _clockNow.hour % 12;
    final minute = _clockNow.minute.toString().padLeft(2, '0');
    final period = _clockNow.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String get _initials {
    final parts = nameController.text.trim().split(RegExp(r'\s+'));
    return parts
            .where((p) => p.isNotEmpty)
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join()
            .isEmpty
        ? 'JM'
        : parts
            .where((p) => p.isNotEmpty)
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();
  }

  Widget _recent(String text, IconData icon) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
          backgroundColor: const Color(0xffe9eef5),
          child: Icon(icon, color: blue, size: 18)),
      title: Text(text,
          style: const TextStyle(
              fontSize: 12, color: navy, fontWeight: FontWeight.w700)),
      trailing: const Icon(Icons.chevron_right, color: Colors.blueGrey),
      onTap: () => setState(() => page = 'planner'));
  Widget _planner() => Column(children: [
        _status(light: true),
        Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [navy, Color(0xff0a559f)]),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(26))),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconButton(
                  onPressed: () => setState(() => page = 'home'),
                  icon: const Icon(Icons.arrow_back, color: Colors.white)),
              const Text('PLAN A JEEPNEY RIDE',
                  style: TextStyle(
                      color: Color(0xff8bc7ff),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6)),
              const SizedBox(height: 6),
              const Text('Plan your trip.',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900)),
              const Text('Choose your starting point and destination.',
                  style: TextStyle(color: Color(0xffcfe7ff), fontSize: 12))
            ])),
        Expanded(
            child: PlannerBody(
                from: from,
                to: to,
                currentLocation: currentLocation,
                locationMessage: locationMessage,
                onUseCurrentLocation: _useCurrentLocation,
                onPick: (place, isFrom) {
                  setState(() {
                    if (isFrom) {
                      from = place;
                    } else {
                      to = place;
                    }
                    origin = from?.label ?? '';
                    destination = to?.label ?? '';
                  });
                },
                onFind: _findRoute))
      ]);
  Widget _routes() => Column(children: [
        _status(),
        _header('Laguna routes', back: () => setState(() => page = 'planner')),
        Expanded(
            child: SingleChildScrollView(
                child: Column(children: [
          if (from != null && to != null)
            RouteMapWidget(
                origin: from!,
                destination: to!,
                route: roadRoute,
                loading: routeLoading,
                alternatives: routeAlternatives,
                selectedRouteIndex: selectedRouteIndex,
                currentLocation: currentLocation,
                progressPosition: tripProgress?.snappedPosition,
                remainingDistanceKm: tripProgress?.remainingKm,
                remainingMinutes: tripProgress?.estimatedMinutesRemaining,
                isTracking: tripTracking,
                onRecenter: _useCurrentLocation)
          else
            _map(height: 205),
          Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xffe7eef5))),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _tripLine('FROM', origin, blue),
                    const Divider(height: 24),
                    _tripLine('TO', destination, navy),
                    if (routeLoading)
                      const Padding(
                          padding: EdgeInsets.symmetric(vertical: 22),
                          child: Center(
                              child: Column(children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 10),
                            Text(
                                'Checking Geoapify transit, then road preview...',
                                style: TextStyle(
                                    color: Colors.blueGrey, fontSize: 12))
                          ]))),
                    if (routeError != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Text(routeError!,
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 12))),
                    if (roadRoute != null) ...[
                      if (routeAlternatives.length > 1) ...[
                        const SizedBox(height: 14),
                        const Text('ROUTE OPTIONS',
                            style: TextStyle(
                                color: Colors.blueGrey,
                                fontSize: 9,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (var index = 0;
                                index < routeAlternatives.length;
                                index++)
                              ChoiceChip(
                                selected: index == selectedRouteIndex,
                                selectedColor: const Color(0xffe8e1ff),
                                label: Text(
                                  'Route ${index + 1} · ${routeAlternatives[index].distanceKm.toStringAsFixed(1)} km · ${routeAlternatives[index].durationMinutes} min',
                                  style: TextStyle(
                                    color: index == selectedRouteIndex
                                        ? const Color(0xff4b20f5)
                                        : navy,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onSelected: (_) {
                                  setState(() {
                                    selectedRouteIndex = index;
                                    roadRoute = routeAlternatives[index];
                                    progressTracker = TripProgressTracker(
                                      roadRoute!.points,
                                      _latLng(to!),
                                    );
                                    tripProgress = null;
                                  });
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: routeLoading ? null : _toggleTripTracking,
                          icon: Icon(
                              tripTracking ? Icons.stop : Icons.navigation),
                          label: Text(tripTracking
                              ? 'Stop trip tracking'
                              : 'Start trip tracking'),
                        ),
                      ),
                      if (tripTracking)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            tripProgress == null
                                ? 'Waiting for an accurate GPS fix along this route…'
                                : tripProgress!.arrived
                                    ? 'You appear to be near your destination.'
                                    : '${tripProgress!.approachingDestination ? 'Approaching destination · ' : ''}${tripProgress!.remainingKm.toStringAsFixed(1)} km remaining · passenger device GPS',
                            style: const TextStyle(
                                color: Colors.blueGrey, fontSize: 11),
                          ),
                        ),
                      if (tripTracking && tripProgress != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${tripProgress!.distanceAlongKm.toStringAsFixed(1)} km traveled along route',
                            style: const TextStyle(
                                color: Colors.blueGrey, fontSize: 10),
                          ),
                        ),
                      const SizedBox(height: 16),
                      Row(children: [
                        Expanded(
                            child: _metric(
                                tripTracking && tripProgress != null
                                    ? 'DISTANCE LEFT'
                                    : 'ROUTE DISTANCE',
                                '${(tripTracking && tripProgress != null ? tripProgress!.remainingKm : roadRoute!.distanceKm).toStringAsFixed(1)} km',
                                Icons.route)),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _metric(
                                tripTracking ? 'TIME LEFT' : 'ESTIMATED TIME',
                                tripTracking
                                    ? tripProgress?.estimatedMinutesRemaining ==
                                            null
                                        ? 'Calculating…'
                                        : '${tripProgress!.estimatedMinutesRemaining} min'
                                    : '${roadRoute!.durationMinutes} min',
                                Icons.schedule))
                      ]),
                      const SizedBox(height: 12),
                      _fareQuoteCards(_fareQuoteFor(selectedJeepneyType)),
                      const SizedBox(height: 12),
                      Text(
                          '${roadRoute!.label}. The time is an estimate, not a confirmed jeepney timetable. The fares above are distance-based estimates unless a verified operator fare matrix is available.',
                          style: const TextStyle(
                              color: Colors.blueGrey,
                              fontSize: 10,
                              height: 1.5)),
                      if (roadRoute!.instructions.isNotEmpty)
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('Available directions',
                              style: TextStyle(
                                  color: navy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                          children: roadRoute!.instructions
                              .map((step) => ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.turn_right,
                                        color: blue, size: 18),
                                    title: Text(step.text,
                                        style: const TextStyle(fontSize: 11)),
                                    trailing: Text(
                                        '${(step.distanceMeters / 1000).toStringAsFixed(1)} km',
                                        style: const TextStyle(fontSize: 10)),
                                  ))
                              .toList(),
                        ),
                    ] else if (!routeLoading && routeError == null) ...[
                      const SizedBox(height: 16),
                      const Text(
                          'Choose locations to check transit availability and request a Geoapify road preview if needed.',
                          style:
                              TextStyle(color: Colors.blueGrey, fontSize: 12)),
                    ],
                    const SizedBox(height: 14),
                    Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: const Color(0xfffff7e8),
                            borderRadius: BorderRadius.circular(13)),
                        child: const Text(
                            'GPS tracking locates the passenger’s device, not the jeepney vehicle. Geoapify directions are not a verified local jeepney route. Fares without a verified route-specific database record remain marked unverified.',
                            style: TextStyle(
                                color: Color(0xff78551a),
                                fontSize: 11,
                                height: 1.5))),
                    const SizedBox(height: 12),
                    _tripResultActions(),
                  ])),
        ]))),
      ]);
  Widget _metric(String label, String value, IconData icon) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xffeef5ff),
          borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: blue, size: 18),
        const SizedBox(height: 8),
        Text(label,
            style: const TextStyle(
                color: Colors.blueGrey,
                fontSize: 8,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(value,
            style: const TextStyle(
                color: navy, fontSize: 17, fontWeight: FontWeight.w900))
      ]));

  Widget _tripResultActions() => LayoutBuilder(builder: (context, constraints) {
        final fareButton = FilledButton.icon(
          onPressed: () => setState(() => page = 'fare'),
          icon: const Icon(Icons.payments_outlined),
          label: const Text('View fare estimate'),
          style: FilledButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );
        final changeButton = OutlinedButton.icon(
          onPressed: () => setState(() => page = 'planner'),
          icon: const Icon(Icons.edit_location_alt_outlined),
          label: const Text('Change locations'),
          style: OutlinedButton.styleFrom(
            foregroundColor: navy,
            minimumSize: const Size.fromHeight(50),
            side: const BorderSide(color: Color(0xffd9e5f0)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        );

        if (constraints.maxWidth < 430) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              fareButton,
              const SizedBox(height: 8),
              changeButton,
            ],
          );
        }
        return Row(children: [
          Expanded(child: fareButton),
          const SizedBox(width: 10),
          Expanded(child: changeButton),
        ]);
      });

  Widget _passengerCategoryOption(String category) {
    final selected = passenger == category;
    return Material(
      color: selected ? const Color(0xffeef5ff) : const Color(0xfff8fafc),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => setState(() => passenger = category),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? blue : const Color(0xffe3eaf2),
            ),
          ),
          child: Row(children: [
            Radio<String>(value: category, activeColor: blue),
            Expanded(
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? navy : const Color(0xff3f4854),
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tripLine(String label, String value, Color color) => Row(children: [
        Icon(Icons.location_on, color: color, size: 18),
        const SizedBox(width: 9),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 9,
                  color: Colors.blueGrey,
                  fontWeight: FontWeight.w800)),
          Text(value.isEmpty ? 'Not selected' : value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, color: navy, fontWeight: FontWeight.w700))
        ]))
      ]);
  FareQuote? _fareQuoteFor(JeepneyType type) {
    final startId = _locationId(from);
    final endId = _locationId(to);
    final route = roadRoute;
    if (route == null) return null;
    final guideQuote = type == JeepneyType.traditional
        ? _fareGuideQuoteForSelectedRoute()
        : null;
    if (guideQuote != null) return guideQuote.toFareQuote();
    if (startId == null || endId == null) return null;
    return const FareRepository().quoteForRoute(
      originLocationId: startId,
      destinationLocationId: endId,
      routeId: 'geoapify:${route.kind.name}:$startId:$endId',
      distanceKm: route.distanceKm,
      jeepneyType: type,
    );
  }

  FareGuideQuote? _fareGuideQuoteForSelectedRoute() {
    if (roadRoute == null) return null;
    final guide = _selectedFareGuide();
    if (guide == null) return null;
    return const FareRepository().quoteForFareGuideStops(
      originLocationId: guide.originLocationId,
      destinationLocationId: guide.destinationLocationId,
      boardingKilometer: guideBoardingKilometer,
      destinationKilometer: guideDestinationKilometer,
    );
  }

  LtfrbFareGuide? _selectedFareGuide() {
    final startId = _locationId(from);
    final endId = _locationId(to);
    for (final guide in ltfrbFareGuides) {
      if (guide.matches(startId ?? '', endId ?? '')) return guide;
    }
    return null;
  }

  Widget _officialFareGuideCalculator() {
    final guide = _selectedFareGuide();
    final routeMatchesGuide = guide != null;
    final quote =
        routeMatchesGuide && selectedJeepneyType == JeepneyType.traditional
            ? _fareGuideQuoteForSelectedRoute()
            : null;

    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('OFFICIAL LTFRB FARE GUIDE',
            style: TextStyle(
                color: navy, fontSize: 10, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text(
          'Santa Cruz, Laguna ↔ San Pablo City, Laguna · Plate DVD353 · Effective September 28, 2026',
          style: TextStyle(color: Colors.blueGrey, fontSize: 10, height: 1.45),
        ),
        const SizedBox(height: 4),
        const Text(
          '34 km · Regular: ₱14.00 for the first 4 km, then ₱2.00/km · S/E/D: ₱11.25 minimum, then ₱1.60/km (20% discount)',
          style: TextStyle(color: Colors.blueGrey, fontSize: 9, height: 1.4),
        ),
        if (routeMatchesGuide &&
            selectedJeepneyType == JeepneyType.traditional) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            key: ValueKey('boarding-${guide.id}-$guideBoardingKilometer'),
            initialValue:
                guideBoardingKilometer.clamp(0, guide.stops.length - 1),
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Boarding location',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final stop in guide.stops)
                DropdownMenuItem(
                  value: stop.kilometer,
                  child: Text('${stop.name} · km ${stop.kilometer}',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() {
              if (value != null) {
                guideBoardingKilometer = value;
                if (guideDestinationKilometer <= value) {
                  guideDestinationKilometer =
                      (value + 1).clamp(0, guide.stops.length - 1);
                }
              }
            }),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: ValueKey('destination-${guide.id}-$guideDestinationKilometer'),
            initialValue:
                guideDestinationKilometer.clamp(0, guide.stops.length - 1),
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Destination',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final stop in guide.stops
                  .where((stop) => stop.kilometer > guideBoardingKilometer))
                DropdownMenuItem(
                  value: stop.kilometer,
                  child: Text('${stop.name} · km ${stop.kilometer}',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() {
              if (value != null && value > guideBoardingKilometer) {
                guideDestinationKilometer = value;
              }
            }),
          ),
          const SizedBox(height: 12),
          if (quote == null)
            const Text('Choose a destination farther along this route.',
                style: TextStyle(color: Colors.deepOrange, fontSize: 11))
          else ...[
            _tripLine('BOARDING LOCATION', quote.boardingStop.name, blue),
            const Divider(height: 16),
            _tripLine('DESTINATION', quote.destinationStop.name, navy),
            const SizedBox(height: 8),
            _guideFareRow('Distance', '${quote.distanceKm} km'),
            _guideFareRow(
                'Regular fare', '₱${quote.regularFare.toStringAsFixed(2)}'),
            _guideFareRow('Discounted fare',
                '₱${quote.discountedFare.toStringAsFixed(2)}'),
            _guideFareRow('Passenger type', passenger),
            _guideFareRow(
                'Final fare', '₱${quote.fareFor(passenger).toStringAsFixed(2)}',
                emphasize: true),
          ],
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              routeMatchesGuide
                  ? 'This guide is for the traditional jeepney route. Choose Traditional to use its fares.'
                  : 'Select the Santa Cruz–San Pablo official route to use its stop-by-stop fares. Other routes remain unverified unless an operator fare matrix is available.',
              style: const TextStyle(
                  color: Colors.blueGrey, fontSize: 10, height: 1.4),
            ),
          ),
        const SizedBox(height: 8),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('View Official Fare Guide',
              style: TextStyle(
                  color: blue, fontSize: 12, fontWeight: FontWeight.w800)),
          subtitle: const Text(
              'All stops, kilometer markers, regular and S/E/D fares',
              style: TextStyle(fontSize: 9)),
          children: [
            for (final direction in ltfrbFareGuides) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Text(
                      '${direction.originName} → ${direction.destinationName}',
                      style: const TextStyle(
                          color: navy,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 14,
                  horizontalMargin: 6,
                  headingRowHeight: 34,
                  dataRowMinHeight: 30,
                  dataRowMaxHeight: 34,
                  columns: const [
                    DataColumn(label: Text('KM')),
                    DataColumn(label: Text('PARTICULARS')),
                    DataColumn(label: Text('REG.')),
                    DataColumn(label: Text('S/E/D')),
                  ],
                  rows: [
                    for (final stop in direction.stops)
                      DataRow(cells: [
                        DataCell(Text('${stop.kilometer}')),
                        DataCell(Text(stop.name)),
                        DataCell(
                            Text('₱${stop.regularFare.toStringAsFixed(2)}')),
                        DataCell(
                            Text('₱${stop.discountedFare.toStringAsFixed(2)}')),
                      ]),
                  ],
                ),
              ),
            ],
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                    'S/E/D: Student, Elderly/Senior Citizen, and Disabled/PWD (20% discount).',
                    style: TextStyle(color: Colors.blueGrey, fontSize: 9)),
              ),
            ),
          ],
        ),
      ],
    ));
  }

  Widget _guideFareRow(String label, String value, {bool emphasize = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                    color: emphasize ? navy : Colors.blueGrey,
                    fontWeight: emphasize ? FontWeight.w900 : FontWeight.w600,
                    fontSize: emphasize ? 13 : 11,
                  ))),
          Text(value,
              style: TextStyle(
                color: navy,
                fontWeight: FontWeight.w900,
                fontSize: emphasize ? 15 : 12,
              )),
        ]),
      );

  Widget _fareQuoteCards(FareQuote? quote) => _card(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              quote?.isVerified == true
                  ? 'OFFICIAL ROUTE FARES'
                  : 'ESTIMATED FARES',
              style: const TextStyle(
                  color: navy, fontSize: 10, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(selectedJeepneyType.label,
              style: const TextStyle(color: Colors.blueGrey, fontSize: 11)),
          const SizedBox(height: 10),
          SegmentedButton<JeepneyType>(
            segments: const [
              ButtonSegment(
                  value: JeepneyType.traditional,
                  label: Text('Traditional', style: TextStyle(fontSize: 10))),
              ButtonSegment(
                  value: JeepneyType.modernized,
                  label: Text('Modernized', style: TextStyle(fontSize: 10))),
            ],
            selected: {selectedJeepneyType},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                setState(() => selectedJeepneyType = selection.first);
              }
            },
          ),
          const SizedBox(height: 12),
          for (final pair in const [
            ['Regular', 'Student'],
            ['Senior Citizen', 'PWD'],
          ]) ...[
            Row(children: [
              Expanded(child: _fareAmountTile(pair[0], quote)),
              const SizedBox(width: 8),
              Expanded(child: _fareAmountTile(pair[1], quote)),
            ]),
            if (pair.first != 'Senior Citizen') const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
          Text(
            quote == null
                ? 'Load a route to calculate a fare estimate.'
                : quote.isVerified
                    ? 'Verified operator fare matrix · ${quote.source}'
                    : 'Estimated from the LTFRB general rates using the Geoapify route distance. No verified fare matrix is loaded for this route.',
            style: const TextStyle(
                color: Colors.blueGrey, fontSize: 9, height: 1.45),
          ),
          const SizedBox(height: 3),
          const Text(
            'Discounted fares apply to eligible students, senior citizens, and PWD passengers; proof may be required.',
            style: TextStyle(color: Colors.blueGrey, fontSize: 9, height: 1.4),
          ),
        ],
      ));

  Widget _fareAmountTile(String category, FareQuote? quote) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xfff4f7fb),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.blueGrey,
                  fontSize: 10,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            quote?.fareFor(category) == null
                ? '—'
                : '₱${quote!.fareFor(category)!.toStringAsFixed(2)}',
            style: const TextStyle(
                color: navy, fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ]),
      );

  bool fareEligibilityConfirmed = false;

  int get configuredFareRecordCount => RouteFareService.verifiedRecords.length;
  int get verifiedFareRecordCount => RouteFareService.verifiedRecords
      .where((record) => record.isVerified)
      .length;
  int get unverifiedFareRecordCount => const FareRepository()
      .recordsForSupportedLocations(
        lagunaLocations.map((location) => location.id),
      )
      .where((record) => !record.isVerified)
      .length;

  String? _locationId(Place? place) {
    if (place == null) return null;
    final label = place.label.toLowerCase();
    for (final location in lagunaLocations) {
      if (label.contains(location.municipality.toLowerCase())) {
        return location.id;
      }
    }
    return null;
  }

  Widget _fare() => Column(children: [
        _status(),
        _header('Fare estimate'),
        Expanded(
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [navy, Color(0xff1260ae)]),
                          borderRadius: BorderRadius.circular(22)),
                      child: Column(children: [
                        const Icon(Icons.account_balance_wallet_outlined,
                            color: Colors.white, size: 26),
                        const SizedBox(height: 10),
                        const Text('ROUTE FARE',
                            style: TextStyle(
                                color: Color(0xffcfe7ff),
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                        Text(
                            _fareQuoteFor(selectedJeepneyType)
                                        ?.fareFor(passenger) ==
                                    null
                                ? 'Not available'
                                : '₱${_fareQuoteFor(selectedJeepneyType)!.fareFor(passenger)!.toStringAsFixed(2)}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w900)),
                        Text('$passenger · one way',
                            style: const TextStyle(color: Color(0xffcfe7ff))),
                        const SizedBox(height: 10),
                        Text(
                            _fareQuoteFor(selectedJeepneyType)?.isVerified ==
                                    true
                                ? 'Verified route-specific fare'
                                : 'Distance-based fare estimate',
                            style: const TextStyle(
                                color: Color(0xffcfe7ff), fontSize: 10))
                      ])),
                  const SizedBox(height: 16),
                  _card(Column(children: [
                    _tripLine('START', origin, blue),
                    const Divider(),
                    _tripLine('DESTINATION', destination, navy)
                  ])),
                  const SizedBox(height: 12),
                  _fareQuoteCards(_fareQuoteFor(selectedJeepneyType)),
                  const SizedBox(height: 12),
                  _officialFareGuideCalculator(),
                  const SizedBox(height: 12),
                  _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Passenger category',
                            style: TextStyle(
                                color: navy, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        RadioGroup<String>(
                            groupValue: passenger,
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => passenger = value);
                              }
                            },
                            child: LayoutBuilder(
                                builder: (context, constraints) {
                              final oneColumn = constraints.maxWidth < 340;
                              final categories = [
                                'Regular',
                                'Student',
                                'Senior Citizen',
                                'PWD'
                              ];
                              return GridView.count(
                                crossAxisCount: oneColumn ? 1 : 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: oneColumn ? 5.2 : 2.65,
                                children: [
                                  for (final category in categories)
                                    _passengerCategoryOption(category),
                                ],
                              );
                            }))
                      ])),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: fareEligibilityConfirmed,
                    onChanged: (value) => setState(
                      () => fareEligibilityConfirmed = value ?? false,
                    ),
                    title: const Text(
                      'I confirm I qualify for the selected discount category',
                      style: TextStyle(fontSize: 12, height: 1.35),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(height: 8),
                  Text(
                      _fareQuoteFor(selectedJeepneyType)?.isVerified == true
                          ? 'This trip uses the official LTFRB DVD353 fare guide. Eligible Student, Senior Citizen, and PWD passengers use the discounted fare; proof may be required.'
                          : 'The general-rate fares above are estimates, not verified operator fares. Eligibility and proof are required to claim statutory passenger discounts.',
                      style: const TextStyle(
                          color: Colors.blueGrey, fontSize: 10, height: 1.5)),
                  const SizedBox(height: 16),
                  _primary(
                      _fareQuoteFor(selectedJeepneyType) == null
                          ? 'Plan a trip'
                          : 'Back to routes',
                      () => setState(() => page =
                          _fareQuoteFor(selectedJeepneyType) == null
                              ? 'planner'
                              : 'routes'))
                ]))),
        _nav()
      ]);
  Widget _card(Widget child) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xffe7eef5))),
      child: child);
  Widget _summary() => Column(children: [
        _status(),
        _header('Trip summary'),
        const Spacer(),
        const Icon(Icons.route_outlined, size: 45, color: blue),
        const Text('No selected route',
            style: TextStyle(color: navy, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        Padding(
            padding: const EdgeInsets.all(20),
            child: _primary(
                'Plan a trip', () => setState(() => page = 'planner'))),
        const Spacer()
      ]);
  Widget _history() {
    final now = DateTime.now();
    final filtered = tripHistory.where((item) {
      final date = DateTime.tryParse(item['searchedAt']?.toString() ?? '');
      final matchesFilter = historyFilter == 'Saved'
          ? item['saved'] == true
          : historyFilter == 'This week'
              ? date != null &&
                  date.isAfter(now.subtract(const Duration(days: 7))) &&
                  !date.isAfter(now)
              : true;
      final searchable =
          '${item['from'] ?? ''} ${item['to'] ?? ''}'.toLowerCase();
      return matchesFilter &&
          searchable.contains(historyQuery.trim().toLowerCase());
    }).toList()
      ..sort((a, b) => (DateTime.tryParse(b['searchedAt']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(a['searchedAt']?.toString() ?? '') ??
              DateTime(1970)));
    final totalFare = tripHistory.fold<double>(
        0, (sum, item) => sum + ((item['farePhp'] as num?)?.toDouble() ?? 0));
    final hasFareEstimates = tripHistory.any((item) => item['farePhp'] != null);

    return Column(children: [
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff082b55), Color(0xff0d559f)]),
        ),
        child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 18, 28),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          nameController.text.trim().isEmpty
                              ? 'YOUR JOURNEYS'
                              : nameController.text.trim().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xff73c2ff),
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.3)),
                      const SizedBox(height: 8),
                      const Text('Trip History',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.5)),
                      const SizedBox(height: 5),
                      const Text('Review your recent Laguna jeepney trips.',
                          style:
                              TextStyle(color: Color(0xffbed7ef), fontSize: 9)),
                    ])),
                IconButton.filledTonal(
                  tooltip: 'Search history',
                  onPressed: () => setState(() {
                    historySearchOpen = !historySearchOpen;
                    if (!historySearchOpen) historyQuery = '';
                  }),
                  icon: Icon(historySearchOpen ? Icons.close : Icons.search,
                      size: 20),
                  style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: .14),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14))),
                ),
              ]),
            )),
      ),
      Expanded(
          child: Container(
        decoration: const BoxDecoration(
            color: canvas,
            borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
        child: tripHistoryLoading
            ? const Center(child: CircularProgressIndicator(color: blue))
            : tripHistoryError != null && tripHistory.isEmpty
                ? Center(
                    child: Padding(
                        padding: const EdgeInsets.all(26),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.cloud_off_outlined,
                              color: blue, size: 32),
                          const SizedBox(height: 10),
                          Text(tripHistoryError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.blueGrey, fontSize: 12)),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                              onPressed: _loadTripHistory,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry')),
                        ])))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    children: [
                        if (tripHistoryError != null)
                          Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: const Color(0xfffff4e5),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Row(children: [
                                Expanded(
                                    child: Text(tripHistoryError!,
                                        style: const TextStyle(
                                            color: Color(0xff8a5a14),
                                            fontSize: 9))),
                                TextButton(
                                    onPressed: _loadTripHistory,
                                    child: const Text('Retry'))
                              ])),
                        if (historySearchOpen)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TextField(
                                  onChanged: (value) =>
                                      setState(() => historyQuery = value),
                                  decoration: InputDecoration(
                                      hintText: 'Search origin or destination',
                                      prefixIcon:
                                          const Icon(Icons.search, size: 18),
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              vertical: 10),
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(13),
                                          borderSide: BorderSide.none)))),
                        Container(
                            height: 78,
                            decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [
                                  Color(0xff164e82),
                                  Color(0xff2b679b)
                                ]),
                                borderRadius: BorderRadius.circular(18)),
                            child: Row(children: [
                              Expanded(
                                  child: _historyStat(
                                      '${tripHistory.length}', 'Total trips')),
                              Container(
                                  width: 1, height: 48, color: Colors.white24),
                              Expanded(
                                  child: _historyStat(
                                      hasFareEstimates
                                          ? '₱${totalFare.toStringAsFixed(2)}'
                                          : '—',
                                      'Estimated fares')),
                            ])),
                        const SizedBox(height: 13),
                        Wrap(
                            spacing: 7,
                            children: ['All trips', 'This week', 'Saved']
                                .map((label) => ChoiceChip(
                                    label: Text(label,
                                        style: TextStyle(
                                            fontSize: 9,
                                            color: historyFilter == label
                                                ? Colors.white
                                                : const Color(0xff718096))),
                                    selected: historyFilter == label,
                                    onSelected: (_) =>
                                        setState(() => historyFilter = label),
                                    selectedColor: blue,
                                    backgroundColor: Colors.white,
                                    side: BorderSide(
                                        color: historyFilter == label
                                            ? blue
                                            : const Color(0xffe3eaf2)),
                                    showCheckmark: false,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4)))
                                .toList()),
                        Padding(
                            padding: const EdgeInsets.only(top: 17, bottom: 5),
                            child: Row(children: [
                              const Expanded(
                                  child: Text('Recent trips',
                                      style: TextStyle(
                                          color: navy,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900))),
                              Text('${filtered.length} trips',
                                  style: const TextStyle(
                                      color: Color(0xff94a3b8), fontSize: 9))
                            ])),
                        if (filtered.isEmpty)
                          Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(17)),
                              child: Column(children: [
                                Icon(Icons.history,
                                    size: 29,
                                    color: blue.withValues(alpha: .8)),
                                const SizedBox(height: 8),
                                Text(
                                    tripHistory.isEmpty
                                        ? 'No trip searches yet'
                                        : 'No matching trips',
                                    style: const TextStyle(
                                        color: navy,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 5),
                                Text(
                                    tripHistory.isEmpty
                                        ? 'Trips appear here after a route is successfully found. Your searches are kept on this device until account history is configured.'
                                        : 'Try a different search or filter.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Colors.blueGrey,
                                        fontSize: 10,
                                        height: 1.45)),
                              ])),
                        ...filtered.map((item) => _historyTripCard(item, now)),
                      ]),
      )),
    ]);
  }

  Widget _historyTripCard(Map<String, dynamic> item, DateTime now) {
    final date = DateTime.tryParse(item['searchedAt']?.toString() ?? '') ?? now;
    final today = DateTime(now.year, now.month, now.day);
    final tripDay = DateTime(date.year, date.month, date.day);
    final dateLabel = tripDay == today
        ? 'TODAY'
        : tripDay == today.subtract(const Duration(days: 1))
            ? 'YESTERDAY'
            : '${date.month}/${date.day}/${date.year}';
    final fare = (item['farePhp'] as num?)?.toDouble();
    final distance = (item['distanceKm'] as num?)?.toDouble();
    final navigatorContext = _navigatorKey.currentContext;
    final searchedTime = navigatorContext == null
        ? '${date.hour}:${date.minute.toString().padLeft(2, '0')}'
        : MaterialLocalizations.of(navigatorContext)
            .formatTimeOfDay(TimeOfDay.fromDateTime(date));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Row(children: [
          const Icon(Icons.circle, size: 7, color: blue),
          const SizedBox(width: 6),
          Text(dateLabel,
              style: const TextStyle(
                  color: Color(0xff8798aa),
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .8)),
        ]),
      ),
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showHistoryTripDetails(item),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(children: [
              Container(
                width: 40,
                height: 46,
                decoration: BoxDecoration(
                    color: const Color(0xffe9f3ff),
                    borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.directions_bus_filled_outlined,
                    color: blue, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'FROM  ${(item['from'] ?? 'Unknown').toString().split(',').first}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: navy,
                              fontSize: 9,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                          'TO  ${(item['to'] ?? 'Unknown').toString().split(',').first}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: navy,
                              fontSize: 9,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                          '$searchedTime · ${distance == null ? 'Distance unavailable' : '${distance.toStringAsFixed(1)} km'}',
                          style: const TextStyle(
                              color: Color(0xff93a3b3), fontSize: 7)),
                    ]),
              ),
              const SizedBox(width: 4),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(fare == null ? '—' : '₱${fare.toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: navy,
                        fontSize: 10,
                        fontWeight: FontWeight.w900)),
                const Text('estimated',
                    style: TextStyle(color: Color(0xffaab6c2), fontSize: 6)),
                const SizedBox(height: 5),
                Icon(item['saved'] == true ? Icons.star : Icons.chevron_right,
                    size: 16,
                    color:
                        item['saved'] == true ? blue : const Color(0xffb5c4d2)),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  void _showHistoryTripDetails(Map<String, dynamic> item) {
    final date = DateTime.tryParse(item['searchedAt']?.toString() ?? '') ??
        DateTime.now();
    showModalBottomSheet<void>(
        context: _navigatorKey.currentContext ?? context,
        backgroundColor: Colors.transparent,
        builder: (context) => Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(24))),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                        child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                                color: const Color(0xffd8e1ea),
                                borderRadius: BorderRadius.circular(4)))),
                    const SizedBox(height: 16),
                    const Text('Trip details',
                        style: TextStyle(
                            color: navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 13),
                    _tripLine(
                        'FROM', item['from']?.toString() ?? 'Unknown', blue),
                    const Divider(height: 20),
                    _tripLine('TO', item['to']?.toString() ?? 'Unknown', navy),
                    const SizedBox(height: 14),
                    Text('Searched ${date.toLocal()}',
                        style: const TextStyle(
                            color: Colors.blueGrey, fontSize: 11)),
                    Text(
                        'Distance: ${item['distanceKm'] == null ? 'Unavailable' : '${(item['distanceKm'] as num).toStringAsFixed(1)} km'} · Estimated time: ${item['durationMinutes'] == null ? 'Unavailable' : '${item['durationMinutes']} min'}',
                        style: const TextStyle(
                            color: Colors.blueGrey, fontSize: 10)),
                    Text(
                        'Vehicle: ${item['vehicleType'] ?? 'Not selected'} · Fare category: ${item['fareType'] ?? 'Unavailable'}',
                        style: const TextStyle(
                            color: Colors.blueGrey, fontSize: 10)),
                    const SizedBox(height: 12),
                    SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                            onPressed: () async {
                              final nextSaved = item['saved'] != true;
                              try {
                                await tripHistoryRepository.setSaved(
                                    item, nextSaved);
                                await _loadTripHistory(showLoading: false);
                                if (context.mounted) Navigator.pop(context);
                              } catch (error) {
                                if (mounted) {
                                  setState(() => tripHistoryError =
                                      'Could not update saved trip. Please retry.');
                                }
                              }
                            },
                            icon: Icon(item['saved'] == true
                                ? Icons.star
                                : Icons.star_border),
                            label: Text(item['saved'] == true
                                ? 'Remove from saved'
                                : 'Save trip'))),
                  ]),
            ));
  }

  Widget _historyStat(String value, String label) => Padding(
      padding: const EdgeInsets.only(left: 18),
      child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900)),
            Text(label,
                style: const TextStyle(color: Color(0xffbcd5ec), fontSize: 8)),
          ]));
  Widget _profile() => Container(
        color: canvas,
        child: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
          final scale =
              (constraints.maxWidth / 375).clamp(.88, 1.12).toDouble();
          final horizontalPadding = (18 * scale).clamp(14.0, 22.0);
          final displayName = nameController.text.trim().isEmpty
              ? 'Set your display name'
              : nameController.text.trim();
          return Column(children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                  horizontalPadding, 14, horizontalPadding, 22),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff082b55), Color(0xff105493)]),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              child: Stack(children: [
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .08), width: 7),
                    ),
                  ),
                ),
                Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Row(children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .14),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: .12)),
                            ),
                            child: const Icon(Icons.directions_bus_rounded,
                                color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                const Text('JEEFARE COMMUTER',
                                    style: TextStyle(
                                        color: Color(0xff84c7ff),
                                        fontSize: 8,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.35)),
                                const SizedBox(height: 4),
                                Text('Profile',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 23 * scale,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 2),
                                const Text('Your details and saved places',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Color(0xffcfe7ff), fontSize: 10)),
                              ])),
                          const SizedBox(width: 8),
                          Material(
                              color: Colors.white.withValues(alpha: .14),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _showProfileSettings(),
                                child: const SizedBox(
                                    width: 42,
                                    height: 42,
                                    child: Icon(Icons.settings_outlined,
                                        color: Colors.white, size: 20)),
                              )),
                        ]))),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                      horizontalPadding, 10, horizontalPadding, 22),
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (profileError != null) _profileErrorBanner(),
                                if (profileLoading)
                                  const LinearProgressIndicator(minHeight: 2),
                                _profileIdentity(displayName, scale),
                                const SizedBox(height: 12),
                                _profileStats(scale),
                                const SizedBox(height: 12),
                                _profilePassengerCard(scale),
                                const SizedBox(height: 18),
                                _profileSavedPlaces(scale),
                                const SizedBox(height: 18),
                                SizedBox(
                                    height: 48,
                                    child: TextButton.icon(
                                      onPressed: _logout,
                                      style: TextButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xfffff0f1),
                                          foregroundColor:
                                              const Color(0xffcf3445),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15))),
                                      icon: const Icon(Icons.logout_rounded,
                                          size: 18),
                                      label: const Text('Log out',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700)),
                                    )),
                                const SizedBox(height: 12),
                                _profileAppVersion(),
                              ])))),
            ),
          ]);
        })),
      );

  Widget _profileIdentity(String displayName, double scale) => Material(
        color: Colors.white,
        elevation: 1,
        shadowColor: const Color(0xff17385d).withValues(alpha: .07),
        borderRadius: BorderRadius.circular(21),
        child: InkWell(
          borderRadius: BorderRadius.circular(21),
          onTap: _editProfile,
          child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                CircleAvatar(
                  radius: 31 * scale,
                  backgroundColor: const Color(0xff1762b5),
                  backgroundImage: profileImageProvider,
                  onBackgroundImageError: profileImageProvider != null
                      ? (_, __) => _handleProfileImageError()
                      : null,
                  child: profileImageProvider == null
                      ? Text(_profileInitials(displayName),
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 17 * scale,
                              fontWeight: FontWeight.w800))
                      : null,
                ),
                const SizedBox(width: 13),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: navy,
                              fontSize: 15 * scale,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                          TripHistoryRepository.currentUserId == null
                              ? 'Local commuter profile'
                              : 'Signed in · ${TripHistoryRepository.currentUserId}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xff91a0b2), fontSize: 10)),
                      const SizedBox(height: 7),
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: const Color(0xffe9f8f1),
                              borderRadius: BorderRadius.circular(8)),
                          child: const Text('JeepFare commuter',
                              style: TextStyle(
                                  color: Color(0xff2a9873),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700))),
                    ])),
                const SizedBox(width: 5),
                const Icon(Icons.edit_outlined, color: blue, size: 18),
              ])),
        ),
      );

  Widget _profileErrorBanner() => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
            color: const Color(0xfffff4e5),
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(
              child: Text(profileError!,
                  style:
                      const TextStyle(color: Color(0xff83591a), fontSize: 10))),
          TextButton(
              onPressed: _loadSavedProfileAndHistory,
              child: const Text('Retry'))
        ]),
      );

  Future<PackageInfo?> _loadAppInfo() async {
    try {
      return await PackageInfo.fromPlatform();
    } catch (error) {
      debugPrint('[JeepFare][Profile] App version unavailable: $error');
      return null;
    }
  }

  Widget _profileAppVersion() => FutureBuilder<PackageInfo?>(
        future: _appInfoFuture,
        builder: (context, snapshot) {
          final info = snapshot.data;
          final label = info != null && info.version.isNotEmpty
              ? 'JeepFare v${info.version} (build ${info.buildNumber})'
              : snapshot.connectionState == ConnectionState.waiting
                  ? 'JeepFare'
                  : 'JeepFare - Version unavailable';
          return Text(
            '$label | Made in the Philippines',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xffa8b7c9), fontSize: 9),
          );
        },
      );

  String _profileInitials(String displayName) {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'JF';
    return parts
        .take(2)
        .map((part) => part.characters.first)
        .join()
        .toUpperCase();
  }

  Widget _profileStats(double scale) => InkWell(
        onTap: () => setState(() => page = 'history'),
        borderRadius: BorderRadius.circular(18),
        child: Row(children: [
          _profileStatCard(
            profileLoading ? '...' : '${tripHistory.length}',
            'Trips recorded',
            Icons.directions_bus_rounded,
            scale,
          ),
          const SizedBox(width: 10),
          _profileStatCard(
            profileLoading
                ? '...'
                : 'PHP ${tripHistory.fold<double>(0, (sum, item) => sum + ((item['farePhp'] as num?)?.toDouble() ?? 0)).toStringAsFixed(0)}',
            'Fare tracked',
            Icons.payments_outlined,
            scale,
          ),
        ]),
      );

  Widget _profilePassengerCard(double scale) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        child: InkWell(
          onTap: _choosePassenger,
          borderRadius: BorderRadius.circular(17),
          child: Padding(
            padding: EdgeInsets.all(12 * scale),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xffeaf3ff),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.sell_outlined, color: blue, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Default passenger',
                        style: TextStyle(
                            color: Color(0xff8796a8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(passenger,
                        style: TextStyle(
                            color: navy,
                            fontSize: 13 * scale,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              const Text('Change',
                  style: TextStyle(
                      color: blue, fontSize: 10, fontWeight: FontWeight.w800)),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: blue, size: 19),
            ]),
          ),
        ),
      );

  Widget _profileStatCard(
          String value, String label, IconData icon, double scale) =>
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 86),
          padding: EdgeInsets.all(12 * scale),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xffe8eef6)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xff17385d).withValues(alpha: .04),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(children: [
            Container(
              width: 34 * scale,
              height: 34 * scale,
              decoration: BoxDecoration(
                color: const Color(0xffedf5ff),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: blue, size: 18 * scale),
            ),
            SizedBox(width: 9 * scale),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: navy,
                          fontSize: 15 * scale,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: const Color(0xff8b9aab),
                          fontSize: 9 * scale,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ]),
        ),
      );

  Widget _profileSavedPlaces(double scale) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text('Saved places',
                  style: TextStyle(
                      color: navy,
                      fontSize: 15 * scale,
                      fontWeight: FontWeight.w800)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xffeaf3ff),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${savedPlaces.length}/8 saved',
                  style: const TextStyle(
                      color: blue, fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 4),
          const Text(
              'Keep your favorite Laguna stops ready for your next trip.',
              style: TextStyle(color: Color(0xff8291a4), fontSize: 11)),
          if (from != null || to != null) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (from != null)
                _savePlaceButton('Save start', from!, Icons.trip_origin),
              if (to != null)
                _savePlaceButton('Save destination', to!, Icons.place_outlined),
            ]),
          ],
          const SizedBox(height: 10),
          if (savedPlaces.isEmpty)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xffe7eef5)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff17385d).withValues(alpha: .035),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(children: [
                const Icon(Icons.bookmark_border_rounded, color: blue),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                      'Save a place from your trip planner to see it here.',
                      style: TextStyle(
                          color: Color(0xff71829a), fontSize: 11, height: 1.4)),
                ),
                TextButton(
                    onPressed: () => setState(() => page = 'planner'),
                    child: const Text('Plan')),
              ]),
            )
          else
            ...savedPlaces.map(_savedPlaceCard),
          if (savedPlaces.length >= 8)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text('Remove a saved place to add another.',
                  style: TextStyle(color: Color(0xff8291a4), fontSize: 10)),
            ),
        ],
      );

  Widget _savePlaceButton(String label, Place place, IconData icon) =>
      OutlinedButton.icon(
        onPressed: savedPlaces.length >= 8
            ? null
            : () => _savePlaceToProfile(place),
        icon: Icon(icon, size: 16),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          foregroundColor: blue,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          side: const BorderSide(color: Color(0xffdce8f6)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

  Widget _savedPlaceCard(Map<String, dynamic> place) {
    final label = place['label']?.toString() ?? 'Saved place';
    final detail = [
      place['municipality']?.toString(),
      place['county']?.toString(),
    ].where((part) => part != null && part.isNotEmpty).join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xffe7eef5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xff17385d).withValues(alpha: .035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 12, right: 5),
        leading: const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xffeaf3ff),
          child: Icon(Icons.place_rounded, color: blue, size: 18),
        ),
        title: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: navy, fontSize: 12, fontWeight: FontWeight.w700)),
        subtitle: Text(detail.isEmpty ? 'Saved on this device' : detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xff91a0b2), fontSize: 11)),
        trailing: PopupMenuButton<String>(
          tooltip: 'Saved place actions',
          onSelected: (action) {
            if (action == 'origin') _useSavedPlace(place, asOrigin: true);
            if (action == 'destination') {
              _useSavedPlace(place, asOrigin: false);
            }
            if (action == 'remove') _removeSavedPlace(place);
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'origin', child: Text('Use as start')),
            PopupMenuItem(
                value: 'destination', child: Text('Use as destination')),
            PopupMenuItem(value: 'remove', child: Text('Remove')),
          ],
          icon: const Icon(Icons.more_vert, color: Color(0xff71829a)),
        ),
      ),
    );
  }

  void _showProfileMessage(String title, String message) {
    showDialog<void>(
      context: _navigatorKey.currentContext ?? context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _showProfileSettings() async {
    // Wait for the settings sheet route to finish popping before opening the
    // next sheet. Popping and pushing another modal in the same tap callback
    // deactivates the old sheet while its InkWell/InheritedWidget dependents
    // are still attached, which triggers the framework assertions seen on web.
    final action = await showModalBottomSheet<String>(
      context: _navigatorKey.currentContext ?? context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Profile settings',
                  style: TextStyle(
                      color: navy, fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.person_outline, color: blue),
              title: const Text('Edit display name'),
              onTap: () => Navigator.pop(sheetContext, 'edit-profile'),
            ),
            ListTile(
              leading: const Icon(Icons.sell_outlined, color: blue),
              title: const Text('Default passenger'),
              subtitle: Text(passenger),
              onTap: () => Navigator.pop(sheetContext, 'passenger'),
            ),
          ]),
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'edit-profile') {
      await _editProfile();
    } else if (action == 'passenger') {
      await _choosePassenger();
    }
  }

  Future<void> _choosePassenger() async {
    const choices = ['Regular', 'Student', 'Senior Citizen', 'PWD'];
    final selected = await showModalBottomSheet<String>(
      context: _navigatorKey.currentContext ?? context,
      showDragHandle: true,
      builder: (context) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const ListTile(
            title: Text('Default passenger',
                style: TextStyle(color: navy, fontWeight: FontWeight.w800))),
        RadioGroup<String>(
          groupValue: passenger,
          onChanged: (choice) => Navigator.pop(context, choice),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: choices
                .map((value) => RadioListTile<String>(
                      title: Text(value),
                      value: value,
                    ))
                .toList(),
          ),
        ),
      ])),
    );
    if (selected != null) await _savePassengerPreference(selected);
  }
}

class _PersistentTab extends StatefulWidget {
  const _PersistentTab({required this.active, required this.builder});

  final bool active;
  final WidgetBuilder builder;

  @override
  State<_PersistentTab> createState() => _PersistentTabState();
}

class _PersistentTabState extends State<_PersistentTab> {
  late bool _hasBeenVisited;

  @override
  void initState() {
    super.initState();
    _hasBeenVisited = widget.active;
  }

  @override
  void didUpdateWidget(covariant _PersistentTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active) _hasBeenVisited = true;
  }

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !widget.active,
      child: TickerMode(
        enabled: widget.active,
        child:
            _hasBeenVisited ? widget.builder(context) : const SizedBox.shrink(),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.initialName,
    required this.initialPhotoBase64,
  });

  final String initialName;
  final String initialPhotoBase64;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameController;
  late String _photoBase64;
  ImageProvider? _photoProvider;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _photoBase64 = widget.initialPhotoBase64;
    if (_photoBase64.isNotEmpty) {
      try {
        _photoProvider = MemoryImage(base64Decode(_photoBase64));
      } catch (error) {
        debugPrint('[JeepFare][Profile] Invalid photo preview: $error');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return initials.isEmpty ? '?' : initials;
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 640,
    );
    if (file == null || !mounted) return;
    try {
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 3 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Choose an image smaller than 3 MB.'),
        ));
        return;
      }
      setState(() {
        _photoBase64 = base64Encode(bytes);
        _photoProvider = MemoryImage(bytes);
      });
    } catch (error) {
      debugPrint('[JeepFare][Profile] Photo selection failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save that photo. Please try another image.'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            8,
            22,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Edit profile',
                  style: TextStyle(
                      color: navy, fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  hintText: 'Enter your name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 4),
              Row(children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: const Color(0xff1762b5),
                  backgroundImage: _photoProvider,
                  child: _photoProvider == null
                      ? Text(_initials(_nameController.text))
                      : null,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Photo preview',
                      style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
                ),
              ]),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Change profile photo'),
              ),
              if (_photoBase64.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _photoBase64 = '';
                      _photoProvider = null;
                    }),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove photo'),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(context, {
                  'name': _nameController.text.trim(),
                  'photo': _photoBase64,
                }),
                child: const Text('Save changes'),
              ),
            ],
          ),
        ),
      );
}

class PlannerBody extends StatefulWidget {
  const PlannerBody({
    super.key,
    required this.from,
    required this.to,
    required this.onPick,
    required this.onFind,
    required this.currentLocation,
    required this.locationMessage,
    required this.onUseCurrentLocation,
  });

  final Place? from;
  final Place? to;
  final void Function(Place place, bool isFrom) onPick;
  final VoidCallback onFind;
  final Place? currentLocation;
  final String? locationMessage;
  final Future<void> Function() onUseCurrentLocation;

  @override
  State<PlannerBody> createState() => _PlannerBodyState();
}

class _PlannerBodyState extends State<PlannerBody> {
  static const _lagunaSuggestions = ['Bay, Laguna', 'Santa Cruz, Laguna'];
  static final Map<String, List<Place>> _searchCache = {};
  final controller = TextEditingController();
  Timer? debounce;
  bool fromField = true;
  bool loading = false;
  String error = '';
  List<Place> results = [];
  int searchVersion = 0;

  void search(String query) {
    debounce?.cancel();
    final version = ++searchVersion;
    setState(() {
      error = '';
      results = [];
      loading = false;
    });

    if (query.trim().length < 3) return;
    final normalizedQuery = query.trim().toLowerCase();
    final cached = _searchCache[normalizedQuery];
    if (cached != null) {
      setState(() => results = cached);
      return;
    }

    debounce = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted || version != searchVersion) return;
      setState(() => loading = true);
      try {
        if (geoapifyApiKey.isEmpty) {
          throw Exception(
              'Geoapify is not configured. Launch with --dart-define=GEOAPIFY_API_KEY=YOUR_KEY.');
        }
        final searchText = RegExp(r'\blaguna\b', caseSensitive: false)
                .hasMatch(query)
            ? query
            : RegExp(r'\bphilippines\b', caseSensitive: false).hasMatch(query)
                ? '$query, Laguna'
                : '$query, Laguna, Philippines';
        final uri = Uri.https('api.geoapify.com', '/v1/geocode/search', {
          'text': searchText,
          'format': 'json',
          'limit': '5',
          'filter': '$lagunaGeocodingBounds|countrycode:ph',
          'apiKey': geoapifyApiKey,
        });
        final response = await http.get(uri, headers: const {
          'Accept': 'application/json',
        }).timeout(const Duration(seconds: 15));
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw Exception(
              'Geoapify rejected the API key. Check key restrictions and enabled Geocoding API.');
        }
        if (response.statusCode == 429) {
          throw Exception(
              'Geoapify search quota reached. Please wait and try again.');
        }
        if (response.statusCode != 200) {
          throw Exception(
              'Geoapify search returned HTTP ${response.statusCode}.');
        }
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['results'] as List<dynamic>? ?? const [];
        final places = data
            .whereType<Map<String, dynamic>>()
            .map(Place.fromJson)
            .where((place) =>
                place.label.isNotEmpty &&
                place.isLagunaPlace &&
                _validCoordinate(place))
            .toList(growable: false);
        if (!mounted || version != searchVersion) return;
        _searchCache[normalizedQuery] = places;
        setState(() {
          results = places;
          error = places.isEmpty
              ? 'No matching location found in Laguna. Try Bay, Santa Cruz, or another Laguna municipality.'
              : '';
        });
      } catch (error) {
        if (!mounted || version != searchVersion) return;
        setState(() =>
            this.error = error.toString().replaceFirst('Exception: ', ''));
      } finally {
        if (mounted && version == searchVersion) {
          setState(() => loading = false);
        }
      }
    });
  }

  bool _validCoordinate(Place place) {
    final lat = double.tryParse(place.lat);
    final lon = double.tryParse(place.lon);
    return lat != null &&
        lon != null &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;
  }

  Widget _locationField(bool isFrom) {
    final place = isFrom ? widget.from : widget.to;
    return InkWell(
      onTap: () {
        setState(() {
          fromField = isFrom;
          results = [];
          error = '';
          controller.clear();
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
        child: Row(children: [
          Icon(isFrom ? Icons.trip_origin : Icons.location_on,
              color: isFrom ? blue : navy, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isFrom ? 'CHOOSE START LOCATION' : 'CHOOSE DESTINATION',
                    style: const TextStyle(
                        color: Colors.blueGrey,
                        fontSize: 9,
                        fontWeight: FontWeight.w800)),
                Text(
                  place?.label ??
                      (isFrom
                          ? 'Search for starting point'
                          : 'Search for destination'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: navy, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const Icon(Icons.edit_location_alt_outlined,
              color: Colors.blueGrey, size: 17),
        ]),
      ),
    );
  }

  void swapLocations() {
    final oldOrigin = widget.from;
    final oldDestination = widget.to;
    if (oldDestination != null) widget.onPick(oldDestination, true);
    if (oldOrigin != null) widget.onPick(oldOrigin, false);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: const Color(0xffe7eef5)),
            ),
            child: Column(children: [
              _locationField(true),
              const Divider(height: 1),
              _locationField(false),
            ]),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                final oldFrom = widget.from;
                final oldTo = widget.to;
                if (oldFrom != null) widget.onPick(oldFrom, false);
                if (oldTo != null) widget.onPick(oldTo, true);
              },
              icon: const Icon(Icons.swap_vert),
              label: const Text('Swap start and destination'),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: widget.onUseCurrentLocation,
              icon: const Icon(Icons.my_location),
              label: const Text('Use my current location'),
            ),
          ),
          if (widget.locationMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(widget.locationMessage!,
                  style:
                      const TextStyle(color: Colors.deepOrange, fontSize: 11)),
            ),
          TextField(
            controller: controller,
            onChanged: search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: blue),
              suffixText: 'GEOAPIFY',
              hintText:
                  'Search ${fromField ? 'starting point' : 'destination'}',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xffe2eaf3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: Color(0xffe2eaf3)),
              ),
            ),
          ),
          if (controller.text.isEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Popular Laguna locations',
                  style: TextStyle(color: navy, fontWeight: FontWeight.w800)),
            ),
            for (final suggestion in _lagunaSuggestions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on_outlined, color: blue),
                title: Text(suggestion,
                    style: const TextStyle(
                        color: navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
                subtitle: const Text('Search this location with Geoapify',
                    style: TextStyle(fontSize: 10)),
                onTap: () {
                  controller.text = '$suggestion, Philippines';
                  search(controller.text);
                },
              ),
          ],
          if (controller.text.isEmpty)
            ...lagunaLocations
                .where((location) => !_lagunaSuggestions
                    .any((name) => name == location.displayName))
                .map((location) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading:
                          const Icon(Icons.location_city_outlined, color: blue),
                      title: Text(location.displayName,
                          style: const TextStyle(
                              color: navy,
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                      subtitle: const Text('Resolve coordinates with Geoapify',
                          style: TextStyle(fontSize: 10)),
                      onTap: () {
                        controller.text =
                            '${location.displayName}, Philippines';
                        search(controller.text);
                      },
                    )),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xffeaf3ff),
                borderRadius: BorderRadius.circular(14)),
            child: const Row(children: [
              Icon(Icons.map_outlined, color: blue),
              SizedBox(width: 8),
              Expanded(
                child: Text('Geoapify place search',
                    style: TextStyle(
                        color: navy,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Text(
            loading
                ? 'Searching Geoapify places...'
                : controller.text.isEmpty
                    ? 'Your trip'
                    : 'Search results',
            style: const TextStyle(color: navy, fontWeight: FontWeight.w800),
          ),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(error, style: const TextStyle(color: Colors.red)),
            ),
          if (controller.text.isNotEmpty && controller.text.length < 3)
            const Padding(
              padding: EdgeInsets.only(top: 9),
              child: Text('Enter at least 3 characters to search.',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 11)),
            ),
          ...results.map((place) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on, color: blue),
                title: Text(place.label.split(',').first,
                    style: const TextStyle(
                        fontSize: 12,
                        color: navy,
                        fontWeight: FontWeight.w700)),
                subtitle: Text(place.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10)),
                onTap: () {
                  widget.onPick(place, fromField);
                  setState(() {
                    controller.clear();
                    results = [];
                    error = '';
                  });
                },
              )),
          if (!loading &&
              controller.text.isNotEmpty &&
              results.isEmpty &&
              error.isEmpty &&
              controller.text.length >= 3)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('No matching places found. Try another search.',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 11)),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: widget.from != null && widget.to != null
                  ? widget.onFind
                  : null,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Find routes'),
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xffcbd8e7),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'Geoapify usage is quota limited. Search is debounced and recent query results are cached.',
              style:
                  TextStyle(color: Colors.blueGrey, fontSize: 10, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchVersion++;
    controller.dispose();
    super.dispose();
  }
}
