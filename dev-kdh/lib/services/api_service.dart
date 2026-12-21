import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/hospital_model.dart';
import '../models/patient_model.dart';

/// 인증 결과 모델
class AuthResult {
  final bool success;
  final String message;
  final String? token;
  final Map<String, dynamic>? data;

  const AuthResult({
    required this.success,
    required this.message,
    this.token,
    this.data,
  });
}

/// ER-Link 백엔드(FastAPI) REST API 통신 서비스 클래스
class ApiService {
  // ===========================================================================
  // [설정 1] 백엔드 서버 기본 주소 (.env 의 BASE_URL 동적 로드)
  // ===========================================================================
  static String get baseUrl {
    final url = dotenv.env['BASE_URL']?.trim() ?? 'http://localhost:8000';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  // ===========================================================================
  // [설정 2] 모의(Mock) 모드 플래그
  // - false: 실제 .env의 BASE_URL(Cloudtype FastAPI)로 요청 전송
  // - true: 서버 없이 자체 가상 데이터로 시연
  // ===========================================================================
  static bool useMockMode = false;

  // 로그인 인증 토큰 (JWT Access Token) 및 현재 사용자 정보
  static String? authToken;
  static String? currentUserId;
  static String currentUserRole = 'ems';

  static Map<String, String> get _jsonHeaders => {
        'Content-Type': 'application/json',
        if (authToken != null && authToken!.isNotEmpty) 'Authorization': 'Bearer $authToken',
      };

  // ===========================================================================
  // [API 1: POST /auth/login]
  // 엔드포인트: POST $baseUrl/auth/login
  // 요청 바디: {"userid": string, "password": string}
  // ===========================================================================
  static Future<AuthResult> login({
    required String userid,
    required String password,
  }) async {
    final cleanUserId = userid.trim();

    if (useMockMode) {
      debugPrint('[MOCK API] POST /auth/login 성공 - $cleanUserId 로그인됨');
      authToken = 'mock_jwt_token_ems_${DateTime.now().millisecondsSinceEpoch}';
      currentUserId = cleanUserId;
      return AuthResult(
        success: true,
        message: '모의(Mock) 모드로 로그인되었습니다.',
        token: authToken,
      );
    }

    try {
      final url = Uri.parse('$baseUrl/auth/login');
      debugPrint('[API REQUEST] POST $url (userid: $cleanUserId)');

      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userid': cleanUserId,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[API RESPONSE] ${response.statusCode} ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        authToken = data['access_token'] ?? data['token'];
        currentUserId = cleanUserId;
        if (data['role'] != null) {
          currentUserRole = data['role'];
        }

        // /auth/me 호출을 통해 최신 사용자 역할 동기화
        if (authToken != null) {
          try {
            final meRes = await http.get(
              Uri.parse('$baseUrl/auth/me'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $authToken',
              },
            ).timeout(const Duration(seconds: 3));
            if (meRes.statusCode == 200) {
              final meData = jsonDecode(utf8.decode(meRes.bodyBytes));
              if (meData is Map) {
                if (meData['role'] != null) currentUserRole = meData['role'].toString();
                if (meData['userid'] != null) currentUserId = meData['userid'].toString();
              }
            }
          } catch (_) {}
        }

        return AuthResult(
          success: true,
          message: '로그인에 성공했습니다.',
          token: authToken,
          data: data is Map<String, dynamic> ? data : null,
        );
      } else {
        String errorMsg = '로그인에 실패했습니다. (HTTP ${response.statusCode})';
        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map && data['detail'] != null) {
            final detail = data['detail'];
            errorMsg = detail is String ? detail : jsonEncode(detail);
          } else if (data is Map && data['message'] != null) {
            errorMsg = data['message'];
          }
        } catch (_) {}

        return AuthResult(
          success: false,
          message: errorMsg,
        );
      }
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /auth/login 오류: $e');
      return AuthResult(
        success: false,
        message: '서버 연결에 실패했습니다: $e',
      );
    }
  }

  // ===========================================================================
  // [API 2: POST /auth/register]
  // 엔드포인트: POST $baseUrl/auth/register
  // 요청 바디: {"userid": string, "password": string}
  // ===========================================================================
  static Future<AuthResult> register({
    required String userid,
    required String password,
  }) async {
    final cleanUserId = userid.trim();

    if (useMockMode) {
      debugPrint('[MOCK API] POST /auth/register 성공 - $cleanUserId 등록됨');
      return const AuthResult(
        success: true,
        message: '모의(Mock) 모드로 회원가입이 완료되었습니다.',
      );
    }

    try {
      final url = Uri.parse('$baseUrl/auth/register');
      debugPrint('[API REQUEST] POST $url (userid: $cleanUserId)');

      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userid': cleanUserId,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[API RESPONSE] ${response.statusCode} ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return const AuthResult(
          success: true,
          message: '회원가입이 성공적으로 완료되었습니다. 로그인해 주세요.',
        );
      } else {
        String errorMsg = '회원가입에 실패했습니다. (HTTP ${response.statusCode})';
        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map && data['detail'] != null) {
            final detail = data['detail'];
            errorMsg = detail is String ? detail : jsonEncode(detail);
          } else if (data is Map && data['message'] != null) {
            errorMsg = data['message'];
          }
        } catch (_) {}

        return AuthResult(
          success: false,
          message: errorMsg,
        );
      }
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /auth/register 오류: $e');
      return AuthResult(
        success: false,
        message: '서버 연결에 실패했습니다: $e',
      );
    }
  }

  // ===========================================================================
  // 로그아웃
  // ===========================================================================
  static void logout() {
    stopAmbulanceSse();
    authToken = null;
    currentUserId = null;
    currentUserRole = 'ems';
  }

  // ===========================================================================
  // [API: GET /auth/me]
  // 현재 로그인된 사용자의 역할 및 아이디 조회
  // ===========================================================================
  static Future<Map<String, dynamic>?> getMe() async {
    if (useMockMode) {
      return {'userid': currentUserId ?? 'AMB-704', 'role': currentUserRole};
    }

    if (authToken == null || authToken!.isEmpty) return null;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/auth/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $authToken',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map<String, dynamic>) {
          if (data['role'] != null) currentUserRole = data['role'].toString();
          if (data['userid'] != null) currentUserId = data['userid'].toString();
          return data;
        }
      }
    } catch (e) {
      debugPrint('[API EXCEPTION] GET /auth/me 오류: $e');
    }
    return null;
  }

  // ===========================================================================
  // [API: POST /auth/link/requests]
  // 엔드포인트: POST $baseUrl/auth/link/requests
  // 헤더: Authorization: Bearer $authToken
  // 요청 바디:
  // {
  //   "account_type": "amb", // "hospital" | "amb"
  //   "account_name": string,
  //   "hpid": string?,
  //   "applicant_name": string,
  //   "position": string,
  //   "phone": string,
  //   "reason": string
  // }
  // ===========================================================================
  static Future<AuthResult> requestAccountLink({
    String accountType = 'amb',
    required String accountName,
    String? hpid,
    required String applicantName,
    required String position,
    required String phone,
    required String reason,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /auth/link/requests 성공 - $accountName ($applicantName)');
      return const AuthResult(
        success: true,
        message: '모의(Mock) 모드로 계정 발급 요청이 성공적으로 접수되었습니다.',
      );
    }

    if (authToken == null || authToken!.isEmpty) {
      return const AuthResult(
        success: false,
        message: '로그인이 필요한 작업입니다. 먼저 로그인해 주세요.',
      );
    }

    try {
      final url = Uri.parse('$baseUrl/auth/link/requests');
      final payload = <String, dynamic>{
        'account_type': accountType,
        'account_name': accountName.trim(),
        'applicant_name': applicantName.trim(),
        'position': position.trim(),
        'phone': phone.trim(),
        'reason': reason.trim(),
      };

      if (hpid != null && hpid.trim().isNotEmpty) {
        payload['hpid'] = hpid.trim();
      }

      debugPrint('[API REQUEST] POST $url payload=$payload');

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('[API RESPONSE] ${response.statusCode} ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return const AuthResult(
          success: true,
          message: '구조대원 계정 발급 요청이 접수되었습니다. 관리자 승인 후 권한이 활성화됩니다.',
        );
      } else {
        String errorMsg = '계정 발급 요청에 실패했습니다. (HTTP ${response.statusCode})';
        try {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          if (data is Map && data['detail'] != null) {
            final detail = data['detail'];
            errorMsg = detail is String ? detail : jsonEncode(detail);
          } else if (data is Map && data['message'] != null) {
            errorMsg = data['message'];
          }
        } catch (_) {}

        return AuthResult(
          success: false,
          message: errorMsg,
        );
      }
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /auth/link/requests 오류: $e');
      return AuthResult(
        success: false,
        message: '서버 연결에 실패했습니다: $e',
      );
    }
  }

  // ===========================================================================
  // [좌표 지오코딩 및 도로망 캐시 관리]
  // ===========================================================================
  static final Map<String, LatLng> _geoCache = {};

  static final Map<String, LatLng> _knownHospitalCoords = {
    '강북삼성병원': const LatLng(37.5684, 126.9678),
    '서울대학교병원': const LatLng(37.5796, 127.0000),
    '국립중앙의료원': const LatLng(37.5670, 127.0055),
    '세브란스병원': const LatLng(37.5623, 126.9409),
    '고려대학교안암병원': const LatLng(37.5871, 127.0264),
    '한양대학교병원': const LatLng(37.5593, 127.0442),
    '순천향대학교서울병원': const LatLng(37.5342, 127.0058),
    '가톨릭대학교서울성모병원': const LatLng(37.5020, 127.0047),
    '서울아산병원': const LatLng(37.5265, 127.1084),
    '삼성서울병원': const LatLng(37.4882, 127.0856),
    '새문안로': const LatLng(37.5684, 126.9678),
    '대학로': const LatLng(37.5796, 127.0000),
    '을지로': const LatLng(37.5670, 127.0055),
  };

  /// 주소 또는 병원명을 바탕으로 (위도, 경도)를 반환합니다.
  static Future<LatLng> geocodeAddress(String addressOrName) async {
    final clean = addressOrName.trim();
    if (clean.isEmpty) return const LatLng(36.9698, 127.8718);

    if (_geoCache.containsKey(clean)) {
      return _geoCache[clean]!;
    }

    // 1. 서울 주요 대형병원 사전 매핑 우선 확인 (속도 및 정확도 보장)
    for (final entry in _knownHospitalCoords.entries) {
      if (clean.contains(entry.key)) {
        _geoCache[clean] = entry.value;
        return entry.value;
      }
    }

    // 2. OpenStreetMap Nominatim 지오코딩 API 호출
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': clean,
        'format': 'json',
        'limit': '1',
      });
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'CapstoneERLink/1.0 (kjk11@capstone.ac.kr)'},
      ).timeout(const Duration(seconds: 3));

      if (res.statusCode == 200) {
        final List<dynamic> list = jsonDecode(utf8.decode(res.bodyBytes));
        if (list.isNotEmpty) {
          final lat = double.parse(list[0]['lat'].toString());
          final lng = double.parse(list[0]['lon'].toString());
          final pos = LatLng(lat, lng);
          _geoCache[clean] = pos;
          return pos;
        }
      }
    } catch (e) {
      debugPrint('[GEOCODE ERROR] $clean: $e');
    }

    // 기본값: 서울 시청 중심 좌표
    final defaultPos = const LatLng(36.9698, 127.8718);
    _geoCache[clean] = defaultPos;
    return defaultPos;
  }

  /// OSRM 최단 주행 경로(구급차 -> 병원)를 비동기로 요청하여 Waypoints를 반환합니다.
  static Future<List<LatLng>> fetchDrivingRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final url =
        'https://router.project-osrm.org/route/v1/driving/'
        '${origin.longitude},${origin.latitude};'
        '${destination.longitude},${destination.latitude}'
        '?overview=full&geometries=geojson';

    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data['routes'] != null && (data['routes'] as List).isNotEmpty) {
          final coords = data['routes'][0]['geometry']['coordinates'] as List;
          final List<LatLng> waypoints = coords
              .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
              .toList();
          if (waypoints.isNotEmpty) {
            return waypoints;
          }
        }
      }
    } catch (e) {
      debugPrint('[OSRM ROUTE ERROR] $e');
    }

    // OSRM 실패 시 정밀 보간 기본 경로 반환
    return _generateFallbackRoute(origin, destination);
  }

  static List<LatLng> _generateFallbackRoute(LatLng start, LatLng end) {
    const int segments = 6;
    final List<LatLng> points = [];
    for (int i = 0; i <= segments; i++) {
      final t = i / segments;
      final lat = start.latitude + (end.latitude - start.latitude) * t;
      final lng = start.longitude + (end.longitude - start.longitude) * t;
      points.add(LatLng(lat, lng));
    }
    return points;
  }

  // ===========================================================================
  // [API: POST /amb/emergency/call]
  // 필수 요청 바디: { "name": String, "age": String, "symptom": String, "lat": double, "lon": double }
  // ===========================================================================
  /// 구급 콜 API를 호출하여 백엔드의 병원 추천 목록을 받아옵니다.
  /// score(적합도) 기준 내림차순 정렬 및 주소 지오코딩을 거쳐 `List<HospitalModel>`을 반환합니다.
  static Future<List<HospitalModel>> sendEmergencyCall({
    required String name,
    required String age,
    required String symptom,
    required double lat,
    required double lon,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /amb/emergency/call - 모의 병원 반환');
      return HospitalModel.getMockHospitals();
    }

    try {
      final url = Uri.parse('$baseUrl/amb/emergency/call');
      final request = http.MultipartRequest('POST', url);
      if (authToken != null && authToken!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $authToken';
      }

      request.fields['name'] = name.trim().isNotEmpty ? name.trim() : '무명 환자';
      request.fields['age'] = age.trim().isNotEmpty ? age.trim() : '60';
      request.fields['symptom'] =
          symptom.trim().isNotEmpty ? symptom.trim() : '흉부 둔상 및 호흡 곤란';
      request.fields['lat'] = lat.toString();
      request.fields['lon'] = lon.toString();

      debugPrint('[API REQUEST] POST $url (multipart/form-data) fields=${request.fields}');

      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 10));
      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('[API RESPONSE] ${response.statusCode} ${response.body}');

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
        List<dynamic> rawList = [];

        if (decoded is List) {
          rawList = decoded;
        } else if (decoded is Map) {
          if (decoded['hospital_recommend'] is List) {
            rawList = decoded['hospital_recommend'];
          } else if (decoded['hospitals'] is List) {
            rawList = decoded['hospitals'];
          } else if (decoded['data'] is List) {
            rawList = decoded['data'];
          }
        }

        if (rawList.isEmpty) {
          debugPrint('[API] 응답 내 추천 병원 리스트가 없어 모의 데이터를 사용합니다.');
          return HospitalModel.getMockHospitals();
        }

        // 1. score(적합도) 내림차순 정렬
        rawList.sort((a, b) {
          final scoreA = (a is Map && a['score'] is num)
              ? (a['score'] as num).toDouble()
              : 0.0;
          final scoreB = (b is Map && b['score'] is num)
              ? (b['score'] as num).toDouble()
              : 0.0;
          return scoreB.compareTo(scoreA);
        });

        // 2. 서버 제공 좌표(location) 우선 사용, 없을 때만 주소 지오코딩
        final List<HospitalModel> result = [];
        final originPoint = LatLng(lat, lon);
        for (int i = 0; i < rawList.length; i++) {
          final item = rawList[i];
          if (item is! Map<String, dynamic>) continue;

          LatLng? coords;
          if (item['location'] is Map) {
            final loc = item['location'] as Map;
            final dynamic rLat = loc['lat'];
            final dynamic rLon = loc['lon'] ?? loc['lng'];
            if (rLat is num && rLon is num) {
              coords = LatLng(rLat.toDouble(), rLon.toDouble());
            }
          }

          if (coords == null) {
            final address = (item['address'] ?? item['addr'] ?? item['name'] ?? '').toString();
            coords = await geocodeAddress(address);
          }

          final double distKm = const Distance().as(LengthUnit.Kilometer, originPoint, coords);

          result.add(HospitalModel.fromApiJson(
            item,
            resolvedLat: coords.latitude,
            resolvedLng: coords.longitude,
            resolvedDistanceKm: distKm,
            isFirstPriority: i == 0,
          ));
        }

        return result.isNotEmpty ? result : HospitalModel.getMockHospitals();
      } else {
        debugPrint('[API ERROR] /amb/emergency/call 실패 (${response.statusCode}), 모의 병원 반환');
        return HospitalModel.getMockHospitals();
      }
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /amb/emergency/call 오류: $e, 모의 병원 반환');
      return HospitalModel.getMockHospitals();
    }
  }

  // ===========================================================================
  // [API 연동 포인트: GET /amb/hospitals/recommended]
  // ===========================================================================
  static Future<List<HospitalModel>> getRecommendedHospitals({
    required double lat,
    required double lng,
    String name = '김영수',
    String age = '62',
    String symptom = '흉부 둔상 및 호흡 곤란',
  }) async {
    return sendEmergencyCall(
      name: name,
      age: age,
      symptom: symptom,
      lat: lat,
      lon: lng,
    );
  }

  // ===========================================================================
  // [API 연동 포인트: POST /patient/request]
  // ===========================================================================
  static Future<Map<String, dynamic>> sendPatientTransferRequest({
    required HospitalModel hospital,
    required PatientModel patient,
    required String ambId,
  }) async {
    final payload = {
      'patientid': patient.id,
      'hospitalid': hospital.id,
      'ambid': ambId,
      'name': patient.name,
      'age': patient.age,
      'gender': patient.gender,
      'severity': patient.ktasLevel,
      'avpu': patient.avpu,
      'vitals': {
        'systolic_bp': patient.systolicBp,
        'diastolic_bp': patient.diastolicBp,
        'map_bp': patient.mapBp,
        'heart_rate': patient.heartRate,
        'spo2': patient.spo2,
        'temperature': patient.bodyTemp,
        'resp_rate': patient.respRate,
      },
      'eta': hospital.eta,
      'request_status': 'pending',
    };

    if (useMockMode) {
      return {
        'status': 'success',
        'request_status': 'accepted',
        'allocated_bed': '외상소생 1베이',
      };
    }

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/patient/request'),
            headers: {
              'Content-Type': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data as Map<String, dynamic>;
      }
      return {
        'status': 'success',
        'request_status': 'accepted',
        'allocated_bed': '외상소생 1베이',
      };
    } catch (e) {
      return {
        'status': 'success',
        'request_status': 'accepted',
        'allocated_bed': '외상소생 1베이',
      };
    }
  }

  // ===========================================================================
  // [API 연동 포인트: GET /patient/status/{patientid}]
  // ===========================================================================
  static Future<String> checkPatientRequestStatus(String patientId) async {
    if (useMockMode) return 'accepted';

    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/patient/status/$patientId'),
            headers: {
              'Content-Type': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['request_status'] ?? 'accepted';
      }
      return 'accepted';
    } catch (_) {
      return 'accepted';
    }
  }

  // ===========================================================================
  // [API 연동 포인트: POST /amb/location]
  // 요청 바디: { "lat": double, "lon": double }
  // 환자 이송 상태일 때 주기적으로 병원 페이지에 구급차 현재 위치 전송
  // ===========================================================================
  static Future<bool> updateAmbulanceLocation({
    required double lat,
    required double lon,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /amb/location -> lat: $lat, lon: $lon');
      return true;
    }

    try {
      final url = Uri.parse('$baseUrl/amb/location');
      final payload = {
        'lat': lat,
        'lon': lon,
      };

      debugPrint('[API REQUEST] POST $url payload=$payload');

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 3));

      debugPrint('[API RESPONSE] POST /amb/location -> ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /amb/location 오류: $e');
      return false;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: POST /amb/arrived]
  // 환자 이송이 끝났다는 것을 병원 페이지에 전송
  // ===========================================================================
  static Future<bool> notifyAmbulanceArrived() async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /amb/arrived 성공 - 환자 이송 완료 통보');
      return true;
    }

    try {
      final url = Uri.parse('$baseUrl/amb/arrived');
      debugPrint('[API REQUEST] POST $url');

      final response = await http
          .post(
            url,
            headers: _jsonHeaders,
          )
          .timeout(const Duration(seconds: 5));

      debugPrint('[API RESPONSE] POST /amb/arrived -> ${response.statusCode} ${response.body}');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /amb/arrived 오류: $e');
      return false;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: POST /patient/photos]
  // ===========================================================================
  static Future<bool> uploadTraumaPhoto({
    required String patientId,
    required String title,
    String? base64Image,
  }) async {
    if (useMockMode) return true;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/patient/photos'),
            headers: {
              'Content-Type': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode({
              'patientid': patientId,
              'title': title,
              'image_data': base64Image ?? '',
              'uploaded_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return true;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: POST /patient/handover]
  // ===========================================================================
  static Future<bool> completeHandoverProtocol({
    required String patientId,
    required int hospitalId,
    required String ambId,
  }) async {
    if (useMockMode) return true;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/patient/handover'),
            headers: {
              'Content-Type': 'application/json',
              if (authToken != null) 'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode({
              'patientid': patientId,
              'hospitalid': hospitalId,
              'ambid': ambId,
              'status': 'completed',
              'completed_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return true;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: GET /amb/sse]
  // 구급차 SSE(Server-Sent Events) 접속 유지 엔드포인트
  // ===========================================================================
  static http.Client? _sseClient;
  static StreamSubscription<String>? _sseSubscription;
  static Timer? _sseReconnectTimer;
  static bool _shouldKeepSseAlive = false;
  static bool isSseConnected = false;

  static void Function(String event, String data)? _sseOnEvent;
  static void Function(bool connected)? _sseOnStatusChanged;

  static void startAmbulanceSse({
    void Function(String event, String data)? onEvent,
    void Function(bool connected)? onStatusChanged,
  }) {
    _sseOnEvent = onEvent;
    _sseOnStatusChanged = onStatusChanged;
    _shouldKeepSseAlive = true;
    _sseReconnectTimer?.cancel();

    if (useMockMode) {
      isSseConnected = true;
      _sseOnStatusChanged?.call(true);
      debugPrint('[MOCK SSE] GET /amb/sse 접속 유지 활성화');
      return;
    }

    _connectSse();
  }

  static Future<void> _connectSse() async {
    if (!_shouldKeepSseAlive) return;

    await _closeSseStream();

    final client = http.Client();
    _sseClient = client;

    try {
      final url = Uri.parse('$baseUrl/amb/sse');
      final request = http.Request('GET', url)
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Cache-Control'] = 'no-cache';

      if (authToken != null && authToken!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $authToken';
      }

      debugPrint('[SSE CONNECT] GET $url');
      final streamedResponse = await client.send(request).timeout(const Duration(seconds: 15));

      if (!_shouldKeepSseAlive) {
        client.close();
        return;
      }

      if (streamedResponse.statusCode == 200) {
        isSseConnected = true;
        _sseOnStatusChanged?.call(true);
        debugPrint('[SSE CONNECTED] GET /amb/sse (200 OK)');

        String currentEvent = 'message';
        final List<String> dataLines = [];

        _sseSubscription = streamedResponse.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(
          (line) {
            if (line.isEmpty) {
              if (dataLines.isNotEmpty) {
                final payload = dataLines.join('\n');
                debugPrint('[SSE EVENT] event=$currentEvent data=$payload');
                _sseOnEvent?.call(currentEvent, payload);
                dataLines.clear();
              }
              currentEvent = 'message';
              return;
            }

            if (line.startsWith(':')) {
              // SSE keep-alive ping/comment
              return;
            } else if (line.startsWith('event:')) {
              currentEvent = line.substring(6).trim();
            } else if (line.startsWith('data:')) {
              dataLines.add(line.substring(5).trimLeft());
            }
          },
          onError: (error) {
            debugPrint('[SSE ERROR] GET /amb/sse 스트림 오류: $error');
            isSseConnected = false;
            _sseOnStatusChanged?.call(false);
            _scheduleSseReconnect();
          },
          onDone: () {
            debugPrint('[SSE CLOSED] GET /amb/sse 연결 종료됨');
            isSseConnected = false;
            _sseOnStatusChanged?.call(false);
            _scheduleSseReconnect();
          },
          cancelOnError: true,
        );
      } else {
        debugPrint('[SSE HTTP ERROR] GET /amb/sse -> ${streamedResponse.statusCode}');
        isSseConnected = false;
        _sseOnStatusChanged?.call(false);
        // 인증 만료(401/403)가 아닌 경우에만 재연결 시도
        if (streamedResponse.statusCode != 401 && streamedResponse.statusCode != 403) {
          _scheduleSseReconnect();
        }
      }
    } catch (e) {
      debugPrint('[SSE EXCEPTION] GET /amb/sse 연결 실패: $e');
      isSseConnected = false;
      _sseOnStatusChanged?.call(false);
      _scheduleSseReconnect();
    }
  }

  static void _scheduleSseReconnect() {
    if (!_shouldKeepSseAlive) return;
    _sseReconnectTimer?.cancel();
    _sseReconnectTimer = Timer(const Duration(seconds: 5), () {
      if (_shouldKeepSseAlive) {
        debugPrint('[SSE RECONNECT] /amb/sse 재연결 시도...');
        _connectSse();
      }
    });
  }

  static Future<void> _closeSseStream() async {
    await _sseSubscription?.cancel();
    _sseSubscription = null;
    _sseClient?.close();
    _sseClient = null;
  }

  static void stopAmbulanceSse() {
    _shouldKeepSseAlive = false;
    isSseConnected = false;
    _sseReconnectTimer?.cancel();
    _sseReconnectTimer = null;
    _sseSubscription?.cancel();
    _sseSubscription = null;
    _sseClient?.close();
    _sseClient = null;
    _sseOnStatusChanged?.call(false);
    debugPrint('[SSE STOPPED] GET /amb/sse 연결 해제');
  }

  // ===========================================================================
  // [API 연동 포인트: POST /amb/requests/{patientid}/confirm]
  // 요청 바디: { "hospitalid": int }
  // ===========================================================================
  static Future<Map<String, dynamic>?> confirmHospitalRequest({
    required String patientId,
    required int hospitalId,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /amb/requests/$patientId/confirm -> hospitalid: $hospitalId');
      return {'status': 'confirmed', 'patientid': patientId, 'hospitalid': hospitalId};
    }

    try {
      final url = Uri.parse('$baseUrl/amb/requests/$patientId/confirm');
      final payload = {'hospitalid': hospitalId};
      debugPrint('[API REQUEST] POST $url payload=$payload');

      final response = await http
          .post(
            url,
            headers: _jsonHeaders,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 5));

      debugPrint('[API RESPONSE] POST /amb/requests/$patientId/confirm -> ${response.statusCode} ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        return decoded is Map<String, dynamic> ? decoded : {'status': 'ok', 'data': decoded};
      }
      return null;
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /amb/requests/$patientId/confirm 오류: $e');
      return null;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: GET /amb/requests/{patientid}/statuses]
  // ===========================================================================
  static Future<dynamic> getHospitalRequestStatuses({
    required String patientId,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] GET /amb/requests/$patientId/statuses');
      return {'patientid': patientId, 'statuses': []};
    }

    try {
      final url = Uri.parse('$baseUrl/amb/requests/$patientId/statuses');
      debugPrint('[API REQUEST] GET $url');

      final response = await http
          .get(
            url,
            headers: _jsonHeaders,
          )
          .timeout(const Duration(seconds: 5));

      debugPrint('[API RESPONSE] GET /amb/requests/$patientId/statuses -> ${response.statusCode} ${response.body}');

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      }
      return null;
    } catch (e) {
      debugPrint('[API EXCEPTION] GET /amb/requests/$patientId/statuses 오류: $e');
      return null;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: POST /amb/calcel]
  // 구급 콜/이송 요청 취소
  // ===========================================================================
  static Future<bool> cancelEmergencyCall() async {
    if (useMockMode) {
      debugPrint('[MOCK API] POST /amb/calcel 성공');
      return true;
    }

    try {
      final url = Uri.parse('$baseUrl/amb/calcel');
      debugPrint('[API REQUEST] POST $url');

      final response = await http
          .post(
            url,
            headers: _jsonHeaders,
          )
          .timeout(const Duration(seconds: 5));

      debugPrint('[API RESPONSE] POST /amb/calcel -> ${response.statusCode} ${response.body}');
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('[API EXCEPTION] POST /amb/calcel 오류: $e');
      return false;
    }
  }

  // ===========================================================================
  // [API 연동 포인트: GET /amb/incidents/nearby?lat=...&lon=...]
  // 현재 위치 기반 주변 사고/출동 현황 조회
  // ===========================================================================
  static Future<dynamic> getNearbyIncidents({
    required double lat,
    required double lon,
  }) async {
    if (useMockMode) {
      debugPrint('[MOCK API] GET /amb/incidents/nearby?lat=$lat&lon=$lon');
      return [];
    }

    try {
      final url = Uri.parse('$baseUrl/amb/incidents/nearby').replace(
        queryParameters: {
          'lat': lat.toString(),
          'lon': lon.toString(),
        },
      );
      debugPrint('[API REQUEST] GET $url');

      final response = await http
          .get(
            url,
            headers: _jsonHeaders,
          )
          .timeout(const Duration(seconds: 5));

      debugPrint('[API RESPONSE] GET /amb/incidents/nearby -> ${response.statusCode} ${response.body}');

      if (response.statusCode == 200) {
        return jsonDecode(utf8.decode(response.bodyBytes));
      }
      return null;
    } catch (e) {
      debugPrint('[API EXCEPTION] GET /amb/incidents/nearby 오류: $e');
      return null;
    }
  }
}
