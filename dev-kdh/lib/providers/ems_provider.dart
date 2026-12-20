import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../models/hospital_model.dart';
import '../models/patient_model.dart';
import '../models/navigation_model.dart';
import '../services/api_service.dart';

enum EmsView {
  dashboard, // 119 EMS 응급 이송 콜 (환자 정보 입력 및 긴급 콜 발송)
  splitNavigation, // 119 EMS 추천 병원 3곳 및 네비게이션 지도 화면
}

class EmsProvider extends ChangeNotifier {
  EmsView _currentView = EmsView.dashboard;
  int _selectedSidebarIndex = 0; // 0: 응급 이송 콜, 1: GIS/환자모니터, 2: 지침/약물, 3: ePCR

  bool _isAuthenticated = false;
  bool _isSseConnected = false;
  String _userId = '김민우 반장';
  String _userRole = 'ems';

  late List<HospitalModel> _hospitals;
  late HospitalModel _selectedHospital;
  late PatientModel _patient;
  late NavigationModel _navigation;

  Timer? _tickerTimer;
  String _currentTimeString = '14:28:19 KST';
  int _goldenTimeSeconds = 18 * 60 + 24; // 18분 24초
  int _etaSeconds = 5 * 60 + 42; // 05분 42초
  double _routeProgress = 0.08; // 0.0 to 1.0 along the waypoints
  bool _isTransferActive = false; // 긴급 콜 발송 후 추천 병원/네비 화면 진입 여부
  bool _isNavigationActive = false; // 실제 경로 안내 시작 여부 (안내 시작 버튼을 눌러야 활성화)
  int _locationSyncTick = 0; // 주기적 위치 전송(/amb/location) 타이머 카운터 (3초 간격)
  List<dynamic> _nearbyIncidents = [];

  EmsProvider() {
    _hospitals = HospitalModel.getMockHospitals();
    _selectedHospital = _hospitals.first;
    _patient = PatientModel.createInitialMock();
    _navigation = NavigationModel.createInitialMock();
    _startLiveTicker();
  }

  bool get isAuthenticated => _isAuthenticated;
  bool get isSseConnected => _isSseConnected;
  String get userId => _userId;
  String get userRole => _userRole;

  void loginUser(String userid, {String role = 'ems'}) {
    _isAuthenticated = true;
    _userId = userid;
    _userRole = role;

    // 로그인 시 구급차 SSE(/amb/sse) 접속 유지 시작
    ApiService.startAmbulanceSse(
      onStatusChanged: (connected) {
        _isSseConnected = connected;
        notifyListeners();
      },
      onEvent: (event, data) {
        debugPrint('[EMS SSE] 수신 이벤트=$event, 데이터=$data');
        _extractPatientIdFromSse(data);
        if (event == 'start') {
          _handleSseStartEvent(data);
        }
      },
    );

    // 로그인 시 현재 위치 기반 주변 사고 조회
    fetchNearbyIncidents();

    notifyListeners();
  }

  void logoutUser() {
    _isAuthenticated = false;
    _isSseConnected = false;
    _isTransferActive = false;
    _isNavigationActive = false;
    _currentView = EmsView.dashboard;
    _selectedSidebarIndex = 0;
    ApiService.logout();
    notifyListeners();
  }

  EmsView get currentView => _currentView;
  int get selectedSidebarIndex => _selectedSidebarIndex;
  List<HospitalModel> get hospitals => _hospitals;
  HospitalModel get selectedHospital => _selectedHospital;
  PatientModel get patient => _patient;
  NavigationModel get navigation => _navigation;
  String get currentTimeString => _currentTimeString;
  int get goldenTimeSeconds => _goldenTimeSeconds;
  int get etaSeconds => _etaSeconds;
  bool get isTransferActive => _isTransferActive;
  bool get isNavigationActive => _isNavigationActive;
  List<dynamic> get nearbyIncidents => _nearbyIncidents;

  String get formattedGoldenTime {
    final m = (_goldenTimeSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_goldenTimeSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get formattedEta {
    final m = (_etaSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_etaSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ===========================================================================
  // [환자 정보 동적 업데이트 (구급차 기기 연동 및 직접 입력)]
  // ===========================================================================
  void updatePatient({
    String? name,
    int? age,
    String? gender,
    String? ktasLevel,
    String? symptom,
    int? systolicBp,
    int? diastolicBp,
    int? heartRate,
    int? spo2,
    double? bodyTemp,
    int? respRate,
  }) {
    _patient = _patient.copyWith(
      name: name,
      age: age,
      gender: gender,
      ktasLevel: ktasLevel,
      symptom: symptom,
      systolicBp: systolicBp,
      diastolicBp: diastolicBp,
      heartRate: heartRate,
      spo2: spo2,
      bodyTemp: bodyTemp,
      respRate: respRate,
    );
    notifyListeners();
  }

  // ===========================================================================
  // [API 연동 1: POST /amb/emergency/call 구급 콜 및 추천 병원 목록 조회]
  // ===========================================================================
  bool _isLoadingHospitals = false;
  bool get isLoadingHospitals => _isLoadingHospitals;

  /// [핵심 워크플로우 1]: 긴급 콜 버튼 터치 시 호출 -> 병원 추천 리스트(3곳) 반영 후 네비 대기 화면으로 전환
  Future<void> sendEmergencyCallAndNavigate() async {
    _isLoadingHospitals = true;
    notifyListeners();

    try {
      final List<HospitalModel> list = await ApiService.sendEmergencyCall(
        name: _patient.name,
        age: _patient.age.toString(),
        symptom: _patient.symptom,
        lat: _navigation.currentAmbulanceLocation.latitude,
        lon: _navigation.currentAmbulanceLocation.longitude,
      );

      if (list.isNotEmpty) {
        _hospitals = list;
        final String? apiPatientId = list
            .map((h) => h.patientId)
            .firstWhere((pid) => pid != null && pid.isNotEmpty, orElse: () => null);
        if (apiPatientId != null) {
          _patient = _patient.copyWith(id: apiPatientId);
        }
        _selectedHospital = _isNavigationActive
            ? _findClosestHospital(_navigation.destinationHospitalLocation)
            : list.first;
      }
    } catch (e) {
      debugPrint('[EMS PROVIDER] sendEmergencyCallAndNavigate 오류: $e');
    } finally {
      _isLoadingHospitals = false;
    }

    _isTransferActive = true;
    _currentView = EmsView.splitNavigation;
    _selectedSidebarIndex = 0;

    if (!_isNavigationActive) {
      // 네비 시작 전에는 지도에 병원 마커만 표시하기 위해 경로선은 비워둠
      _navigation = _navigation.copyWith(
        destinationHospitalLocation: LatLng(_selectedHospital.lat, _selectedHospital.lng),
        routeWaypoints: [],
        nextTurnInstruction: '병원 선택 후 "네비 안내 시작" 버튼을 터치하십시오.',
      );
    }

    notifyListeners();
  }

  void _extractPatientIdFromSse(String rawData) {
    try {
      final decoded = jsonDecode(rawData);
      if (decoded is Map) {
        final dynamic pid = decoded['patientid'] ?? decoded['patient_id'];
        if (pid != null && pid.toString().isNotEmpty) {
          _patient = _patient.copyWith(id: pid.toString());
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  /// SSE 'start' 이벤트 수신 시 서버가 확정한 병원/경로/ETA로 즉시 네비게이션을 시작합니다.
  void _handleSseStartEvent(String rawData) {
    try {
      final decoded = jsonDecode(rawData);
      if (decoded is! Map) return;

      final double? destLat = (decoded['lat'] as num?)?.toDouble();
      final double? destLon = ((decoded['lon'] ?? decoded['lng']) as num?)?.toDouble();
      final int? etaSec = (decoded['eta'] as num?)?.round();
      final String? ssePatientId =
          (decoded['patientid'] ?? decoded['patient_id'])?.toString();
      if (ssePatientId != null && ssePatientId.isNotEmpty) {
        _patient = _patient.copyWith(id: ssePatientId);
      }

      final List<LatLng> serverPaths = [];
      if (decoded['paths'] is List) {
        for (final p in (decoded['paths'] as List)) {
          if (p is Map && p['lat'] is num && (p['lon'] ?? p['lng']) is num) {
            serverPaths.add(
              LatLng(
                (p['lat'] as num).toDouble(),
                ((p['lon'] ?? p['lng']) as num).toDouble(),
              ),
            );
          }
        }
      }

      if (destLat == null || destLon == null) return;
      final destLoc = LatLng(destLat, destLon);

      // 추천 병원 목록에서 좌표가 가장 가까운 병원 매칭
      if (_hospitals.isNotEmpty) {
        _selectedHospital = _findClosestHospital(destLoc);
      }

      if (etaSec != null && etaSec > 0) {
        _etaSeconds = etaSec;
      }

      _isTransferActive = true;
      _isNavigationActive = true;
      _routeProgress = 0.0;
      _locationSyncTick = 0;
      _currentView = EmsView.splitNavigation;
      _selectedSidebarIndex = 0;

      final ambLoc = serverPaths.isNotEmpty
          ? serverPaths.first
          : _navigation.currentAmbulanceLocation;
      final int initialSpeed = _calculateSegmentTargetSpeed(serverPaths, 0);
      final double totalPathKm = _calculateRemainingPathKm(serverPaths, 0.0);
      final int computedEtaSec = (etaSec != null && etaSec > 0)
          ? etaSec
          : _estimateEtaSecondsFromWaypoints(serverPaths, 0.0);
      _etaSeconds = computedEtaSec;

      _navigation = NavigationModel(
        nextTurnInstruction: '수용 확정: ${_selectedHospital.name} 방면 이송 시작',
        greenWaveStatus: '스마트 긴급신호(Green Wave) 가동: 서버 경로 수신 완료',
        currentSpeedKmH: initialSpeed,
        etaText: formattedEta,
        etaRemainingSeconds: _etaSeconds,
        remainingDistanceKm: totalPathKm > 0
            ? '${totalPathKm.toStringAsFixed(1)} km'
            : _selectedHospital.distance,
        roadName: _selectedHospital.address,
        coordinatesText:
            '구급차 위치 (${ambLoc.latitude.toStringAsFixed(4)}, ${ambLoc.longitude.toStringAsFixed(4)})',
        currentAmbulanceLocation: ambLoc,
        destinationHospitalLocation: destLoc,
        routeWaypoints: serverPaths,
      );

      ApiService.updateAmbulanceLocation(
        lat: ambLoc.latitude,
        lon: ambLoc.longitude,
      );

      notifyListeners();
    } catch (e) {
      debugPrint('[EMS SSE] start 이벤트 파싱 오류: $e');
    }
  }

  /// [핵심 워크플로우 2]: 1순위 또는 선택 병원의 "네비 안내 시작" 버튼 터치 시 실제 경로 안내 가동
  Future<void> startNavigation({HospitalModel? hospital}) async {
    if (hospital != null) {
      _selectedHospital = hospital;
    }
    _isNavigationActive = true;
    _locationSyncTick = 0;
    await _updateRouteForSelectedHospital();

    // 이송 시작 즉시 현재 위치 1회 전송 (POST /amb/location)
    ApiService.updateAmbulanceLocation(
      lat: _navigation.currentAmbulanceLocation.latitude,
      lon: _navigation.currentAmbulanceLocation.longitude,
    );

    // 선택 병원 수용 확정 (POST /amb/requests/{patientid}/confirm)
    confirmHospitalRequest(hospital: _selectedHospital);

    // 수용 요청 통보
    ApiService.sendPatientTransferRequest(
      hospital: _selectedHospital,
      patient: _patient,
      ambId: 'AMB-704',
    );

    notifyListeners();
  }

  /// [핵심 워크플로우 3]: 사이드 추천 병원 선택 시 해당 병원으로 네비 경로 변경
  Future<void> selectHospital(HospitalModel hospital) async {
    _selectedHospital = hospital;

    if (_isNavigationActive) {
      // 이미 네비 안내가 켜져 있는 상태라면 바로 새 병원 도로망 최단 경로로 갱신
      await _updateRouteForSelectedHospital();
      ApiService.sendPatientTransferRequest(
        hospital: hospital,
        patient: _patient,
        ambId: 'AMB-704',
      );
    } else {
      // 네비 시작 전이면 목적지 위치만 맞춤
      _navigation = _navigation.copyWith(
        destinationHospitalLocation: LatLng(hospital.lat, hospital.lng),
        nextTurnInstruction: '${hospital.name} 선택됨 ("네비 안내 시작"을 눌러 출발)',
      );
    }

    notifyListeners();
  }

  /// 선택된 병원의 위치에 맞춰 OSRM 최단 경로 및 네비게이션 정보를 갱신합니다.
  Future<void> _updateRouteForSelectedHospital() async {
    final hospLocation = LatLng(_selectedHospital.lat, _selectedHospital.lng);
    final List<LatLng> route = await ApiService.fetchDrivingRoute(
      origin: _navigation.currentAmbulanceLocation,
      destination: hospLocation,
    );

    _routeProgress = 0.0;
    final double totalKm = route.length >= 2
        ? _computeRemainingRouteKm(route, 0, _navigation.currentAmbulanceLocation)
        : (_selectedHospital.distanceKm > 0 ? _selectedHospital.distanceKm : 1.2);
    final int computedEtaSec = _estimateEtaSecondsFromWaypoints(route, 0.0);
    if (computedEtaSec > 0) {
      _etaSeconds = computedEtaSec;
    } else {
      _etaSeconds = _parseHospitalEtaSeconds(_selectedHospital, totalKm);
    }
    final int initialSpeed = _calculateSegmentTargetSpeed(route, 0);

    _navigation = NavigationModel(
      nextTurnInstruction: '250m 앞 직진 후 ${_selectedHospital.name} 방면 진입',
      greenWaveStatus: '스마트 긴급신호(Green Wave) 가동: 경로 연동 완료',
      currentSpeedKmH: initialSpeed,
      etaText: formattedEta,
      etaRemainingSeconds: _etaSeconds,
      remainingDistanceKm: '${totalKm.toStringAsFixed(2)} km',
      roadName: _resolveLocationLabel(_navigation.currentAmbulanceLocation),
      coordinatesText: '이송 시작 (진행률 0%)',
      currentAmbulanceLocation: _navigation.currentAmbulanceLocation,
      destinationHospitalLocation: hospLocation,
      routeWaypoints: route,
    );
    notifyListeners();
  }

  int _parseHospitalEtaSeconds(HospitalModel hospital, double fallbackKm) {
    final eta = hospital.eta;
    int minutes = 0;
    int seconds = 0;
    final minMatch = RegExp(r'(\d+)\s*분').firstMatch(eta);
    final secMatch = RegExp(r'(\d+)\s*초').firstMatch(eta);
    if (minMatch != null) minutes = int.tryParse(minMatch.group(1)!) ?? 0;
    if (secMatch != null) seconds = int.tryParse(secMatch.group(1)!) ?? 0;
    final total = minutes * 60 + seconds;
    if (total > 0) return total;
    return (fallbackKm / 60.0 * 3600).round().clamp(60, 3600);
  }

  String _resolveLocationLabel(LatLng pos) {
    // 충주 권역 (한국교통대 충주캠퍼스 ~ 충주 시내)
    if (pos.latitude < 37.2) {
      if (pos.longitude < 127.89) return '충주시 대소원면 (교통대 부근)';
      if (pos.longitude < 127.92) return '충주시 호암동·달천동 일대';
      return '충주시 연수동·시내 일대';
    }
    // 서울 권역 (종로·중구 일대)
    if (pos.longitude < 126.98) return '서울 종로구 새문안로 일대';
    if (pos.latitude > 37.573) return '서울 종로구 대학로 일대';
    return '서울 중구 을지로·청계천 일대';
  }

  double _computeRemainingRouteKm(List<LatLng> waypoints, int startIndex, LatLng currentPos) {
    if (waypoints.length < 2 || startIndex >= waypoints.length - 1) return 0.0;
    const distance = Distance();
    double meters = distance.as(LengthUnit.Meter, currentPos, waypoints[startIndex + 1]);
    for (int i = startIndex + 1; i < waypoints.length - 1; i++) {
      meters += distance.as(LengthUnit.Meter, waypoints[i], waypoints[i + 1]);
    }
    return meters / 1000.0;
  }

  void _startLiveTicker() {
    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final now = DateTime.now();
      _currentTimeString = '${DateFormat('HH:mm:ss').format(now)} KST';

      if (_goldenTimeSeconds > 0) {
        _goldenTimeSeconds--;
      }

      // 실제 네비게이션이 활성화되어 있을 때만 주행 이동 시뮬레이션 및 주기적 위치 전송
      if (_isTransferActive && _isNavigationActive) {
        if (_etaSeconds > 0) {
          _etaSeconds--;
          _routeProgress += 0.003;
          if (_routeProgress > 0.95) _routeProgress = 0.95;
          _updateSimulatedLocation();
        }

        _locationSyncTick++;
        if (_locationSyncTick % 3 == 0) {
          ApiService.updateAmbulanceLocation(
            lat: _navigation.currentAmbulanceLocation.latitude,
            lon: _navigation.currentAmbulanceLocation.longitude,
          );
        }
      }

      notifyListeners();
    });
  }

  /// 추천 병원 목록 중 목표 좌표와 가장 가까운 병원을 반환합니다.
  HospitalModel _findClosestHospital(LatLng target) {
    HospitalModel bestMatch = _hospitals.first;
    double minDist = double.infinity;
    const distance = Distance();
    for (final h in _hospitals) {
      final d = distance.as(LengthUnit.Meter, LatLng(h.lat, h.lng), target);
      if (d < minDist) {
        minDist = d;
        bestMatch = h;
      }
    }
    return bestMatch;
  }

  /// 두 세그먼트 사이의 회전 각도(도, 0~180)를 계산해 코너 급커브 여부를 판별합니다.
  double _segmentTurnAngleDeg(LatLng a, LatLng b, LatLng c) {
    final dx1 = b.longitude - a.longitude;
    final dy1 = b.latitude - a.latitude;
    final dx2 = c.longitude - b.longitude;
    final dy2 = c.latitude - b.latitude;
    final mag1 = math.sqrt(dx1 * dx1 + dy1 * dy1);
    final mag2 = math.sqrt(dx2 * dx2 + dy2 * dy2);
    if (mag1 < 1e-9 || mag2 < 1e-9) return 0.0;
    final cosTheta = ((dx1 * dx2 + dy1 * dy2) / (mag1 * mag2)).clamp(-1.0, 1.0);
    return math.acos(cosTheta) * (180.0 / math.pi);
  }

  /// 세그먼트의 직선 거리와 전후 코너 각도를 반영해 목표 속도(km/h)를 산출합니다.
  int _calculateSegmentTargetSpeed(List<LatLng> waypoints, int segIndex) {
    if (waypoints.length < 2) return 50;
    final idx = segIndex.clamp(0, waypoints.length - 2);
    final segMeters = const Distance().as(
      LengthUnit.Meter,
      waypoints[idx],
      waypoints[idx + 1],
    );

    // 직선 거리가 길수록 최고 속도 상승 (30m 이하: 45km/h ~ 300m 이상: 82km/h)
    final double straightFactor = ((segMeters - 30.0) / 270.0).clamp(0.0, 1.0);
    double targetSpeed = 45.0 + straightFactor * 37.0;

    // 코너(회전 각도)가 클수록 감속 적용
    double maxTurn = 0.0;
    if (idx + 2 < waypoints.length) {
      maxTurn = math.max(
        maxTurn,
        _segmentTurnAngleDeg(waypoints[idx], waypoints[idx + 1], waypoints[idx + 2]),
      );
    }
    if (idx - 1 >= 0) {
      maxTurn = math.max(
        maxTurn,
        _segmentTurnAngleDeg(waypoints[idx - 1], waypoints[idx], waypoints[idx + 1]),
      );
    }

    if (maxTurn > 60) {
      targetSpeed = math.min(targetSpeed, 28.0); // 급커브 감속
    } else if (maxTurn > 30) {
      targetSpeed = math.min(targetSpeed, 42.0); // 일반 코너 감속
    } else if (maxTurn > 15) {
      targetSpeed = math.min(targetSpeed, 56.0); // 완만한 커브 감속
    }

    return targetSpeed.round().clamp(25, 85);
  }

  /// 현재 진행률 이후 남은 실제 경로 거리(km)를 계산합니다.
  double _calculateRemainingPathKm(List<LatLng> waypoints, double progress) {
    if (waypoints.length < 2) return 0.0;
    final totalSegments = waypoints.length - 1;
    final scaledPos = (progress.clamp(0.0, 1.0)) * totalSegments;
    final index = scaledPos.floor().clamp(0, totalSegments - 1);
    final t = scaledPos - index;

    double meters = 0.0;
    const dist = Distance();
    meters += dist.as(LengthUnit.Meter, waypoints[index], waypoints[index + 1]) * (1.0 - t);
    for (int i = index + 1; i < totalSegments; i++) {
      meters += dist.as(LengthUnit.Meter, waypoints[i], waypoints[i + 1]);
    }
    return meters / 1000.0;
  }

  /// 남은 경로의 각 구간 거리 및 코너 감속 속도를 반영해 예상 도착 시간(초)을 계산합니다.
  int _estimateEtaSecondsFromWaypoints(List<LatLng> waypoints, double progress) {
    if (waypoints.length < 2) return 0;
    final totalSegments = waypoints.length - 1;
    final scaledPos = (progress.clamp(0.0, 1.0)) * totalSegments;
    final index = scaledPos.floor().clamp(0, totalSegments - 1);
    final t = scaledPos - index;

    double totalSec = 0.0;
    const dist = Distance();

    for (int i = index; i < totalSegments; i++) {
      double segMeters = dist.as(LengthUnit.Meter, waypoints[i], waypoints[i + 1]);
      if (i == index) segMeters *= (1.0 - t);
      final int speedKmH = _calculateSegmentTargetSpeed(waypoints, i);
      final double speedMps = speedKmH / 3.6;
      if (speedMps > 0) {
        totalSec += segMeters / speedMps;
      }
    }
    return totalSec.ceil();
  }

  void _updateSimulatedLocation() {
    final waypoints = _navigation.routeWaypoints;
    if (waypoints.length < 2) return;

    final totalSegments = waypoints.length - 1;
    final scaledPos = _routeProgress * totalSegments;
    final index = scaledPos.floor().clamp(0, totalSegments - 1);
    final t = scaledPos - index;

    final p1 = waypoints[index];
    final p2 = waypoints[index + 1];

    final currentLat = p1.latitude + (p2.latitude - p1.latitude) * t;
    final currentLng = p1.longitude + (p2.longitude - p1.longitude) * t;

    final currentPos = LatLng(currentLat, currentLng);
    final remainingKm = _computeRemainingRouteKm(waypoints, index, currentPos);

    // 코너 감속 및 직선 가속 반영 (부드러운 속도 변화)
    final int targetSpeed = _calculateSegmentTargetSpeed(waypoints, index);
    final int prevSpeed = _navigation.currentSpeedKmH > 0 ? _navigation.currentSpeedKmH : targetSpeed;
    final int smoothedSpeed = ((prevSpeed * 0.6) + (targetSpeed * 0.4)).round().clamp(25, 85);

    final int dynamicEta = _estimateEtaSecondsFromWaypoints(waypoints, _routeProgress);
    if (dynamicEta > 0) {
      _etaSeconds = dynamicEta;
    }

    final progressPct = (_routeProgress * 100).round().clamp(0, 99);

    _navigation = NavigationModel(
      nextTurnInstruction: _navigation.nextTurnInstruction,
      greenWaveStatus: _navigation.greenWaveStatus,
      currentSpeedKmH: smoothedSpeed,
      etaText: formattedEta,
      etaRemainingSeconds: _etaSeconds,
      remainingDistanceKm: '${remainingKm.toStringAsFixed(2)} km',
      roadName: _resolveLocationLabel(currentPos),
      coordinatesText: '이송 중 (진행률 $progressPct%)',
      currentAmbulanceLocation: currentPos,
      destinationHospitalLocation: _navigation.destinationHospitalLocation,
      routeWaypoints: waypoints,
    );
  }

  // ===========================================================================
  // [사이드바 탭 선택]
  // 0: 응급 이송 콜 (미이송 시 콜 접수 화면, 콜 발송 후엔 병원선택/네비 화면)
  // 1: 응급 GIS 및 환자 모니터 (네비 제외된 실시간 환자 생체/처치/센서 모니터)
  // 2: 응급처치 지침 및 약물
  // 3: ePCR 구급활동일지
  // ===========================================================================
  void setSidebarIndex(int index) {
    _selectedSidebarIndex = index;
    notifyListeners();
  }

  /// 다른 탭에 있을 때 우측 하단 동그란 플로팅 버튼을 눌러 이송/네비게이션 화면으로 복귀
  void returnToTransportView() {
    _selectedSidebarIndex = 0;
    _currentView = EmsView.splitNavigation;
    notifyListeners();
  }

  void startEmergencyTransport() {
    sendEmergencyCallAndNavigate();
  }

  void requestHospital(HospitalModel hospital) {
    startNavigation(hospital: hospital);
  }

  void setAvpu(String scale) {
    _patient = _patient.copyWith(avpu: scale);
    notifyListeners();
  }

  void addClinicalPhoto(String title, String time) {
    final updatedList = List<ClinicalPhotoItem>.from(_patient.clinicalPhotos)
      ..add(ClinicalPhotoItem(
        title: title,
        time: time,
        badge: 'NEW',
      ));
    _patient = _patient.copyWith(clinicalPhotos: updatedList);

    ApiService.uploadTraumaPhoto(
      patientId: _patient.id,
      title: title,
    );

    notifyListeners();
  }

  // ===========================================================================
  // [API 연동 6: POST /patient/handover (병원 도착 및 환자 인계서 전송)]
  // ===========================================================================
  void completeHandover() {
    ApiService.completeHandoverProtocol(
      patientId: _patient.id,
      hospitalId: _selectedHospital.id,
      ambId: 'AMB-704',
    );
  }

  /// [API 연동]: 병원 수용 확정 (POST /amb/requests/{patientid}/confirm)
  Future<bool> confirmHospitalRequest({HospitalModel? hospital}) async {
    final target = hospital ?? _selectedHospital;
    final pid = target.patientId ?? _patient.id;
    if (pid.startsWith('PT-')) {
      debugPrint('[EMS PROVIDER] 실제 patientid가 아직 없어 /confirm 호출을 건너뜁니다. (현재: $pid)');
      return false;
    }
    final res = await ApiService.confirmHospitalRequest(
      patientId: pid,
      hospitalId: target.id,
    );
    return res != null;
  }

  /// [API 연동]: 병원 요청 상태 조회 (GET /amb/requests/{patientid}/statuses)
  Future<dynamic> fetchRequestStatuses() async {
    final pid = _selectedHospital.patientId ?? _patient.id;
    if (pid.startsWith('PT-')) {
      debugPrint('[EMS PROVIDER] 실제 patientid가 아직 없어 /statuses 호출을 건너뜁니다. (현재: $pid)');
      return null;
    }
    return ApiService.getHospitalRequestStatuses(patientId: pid);
  }

  /// [API 연동]: 현재 위치 기반 주변 사고 조회 (GET /amb/incidents/nearby)
  Future<dynamic> fetchNearbyIncidents() async {
    final res = await ApiService.getNearbyIncidents(
      lat: _navigation.currentAmbulanceLocation.latitude,
      lon: _navigation.currentAmbulanceLocation.longitude,
    );
    if (res is List) {
      _nearbyIncidents = res;
      notifyListeners();
    } else if (res is Map && res['incidents'] is List) {
      _nearbyIncidents = res['incidents'] as List;
      notifyListeners();
    }
    return res;
  }

  /// [API 연동]: 긴급 콜/이송 요청 취소 (POST /amb/calcel)
  Future<bool> cancelEmergencyCall() async {
    final ok = await ApiService.cancelEmergencyCall();
    _isTransferActive = false;
    _isNavigationActive = false;
    _locationSyncTick = 0;
    _currentView = EmsView.dashboard;
    _selectedSidebarIndex = 0;
    _navigation = NavigationModel.createInitialMock();
    notifyListeners();
    return ok;
  }

  // ===========================================================================
  // [핵심 워크플로우 4: 출동 임무 종료]
  // 이송 완료 통보(/amb/arrived) 및 인계 후 상태 초기화 -> 첫 대시보드(응급 이송 콜 대기)로 복귀
  // ===========================================================================
  void endMission() {
    ApiService.notifyAmbulanceArrived();
    completeHandover();
    _isTransferActive = false;
    _isNavigationActive = false;
    _locationSyncTick = 0;
    _currentView = EmsView.dashboard;
    _selectedSidebarIndex = 0;
    _goldenTimeSeconds = 18 * 60 + 24;
    _etaSeconds = 5 * 60 + 42;
    _routeProgress = 0.08;
    _patient = PatientModel.createInitialMock();
    _navigation = NavigationModel.createInitialMock();
    notifyListeners();
  }

  @override
  void dispose() {
    _tickerTimer?.cancel();
    ApiService.stopAmbulanceSse();
    super.dispose();
  }
}
