import 'dart:convert';
import 'dart:async'; // Required for Retry Logic
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final _storage = const FlutterSecureStorage();

  // Storage Keys
  static const String _accountsKey = "saved_accounts_list";
  static const String _cookieKey = "auth_cookies";
  static const String _cacheKey = "cached_schedule"; // ✅ NEW: Cache Key

  // URLs
  static const String _baseUrl = "https://register.nu.edu.eg";
  static const String _loginUrl = "$_baseUrl/PowerCampusSelfService/SignIn/Authenticate";
  static const String _scheduleUrl = "$_baseUrl/PowerCampusSelfService/Schedule/Student";
  static const String _periodsUrl = "$_baseUrl/PowerCampusSelfService/Periods/StudentSchedule";

  Map<String, String> get _commonHeaders => {
    "Accept": "application/json",
    "Content-Type": "application/json",
    "Origin": _baseUrl,
    "Referer": "$_baseUrl/PowerCampusSelfService/Home/LogIn?ReturnUrl=%2FPowerCampusSelfService%2F",
  };

  // =====================================================
  // LOGIN
  // =====================================================
  Future<String?> login(String username, String password, bool rememberMe) async {
    try {
      final response = await http.post(
        Uri.parse(_loginUrl),
        headers: _commonHeaders,
        body: jsonEncode({"username": username, "password": password}),
      );

      if (response.statusCode != 200) {
        return "Server error: ${response.statusCode}";
      }

      String? rawCookie = response.headers['set-cookie'];
      if (rawCookie == null || rawCookie.isEmpty) {
        return "Login failed: No cookies received.";
      }

      String formattedCookies = _processCookies(rawCookie);
      await _storage.write(key: _cookieKey, value: formattedCookies);

      if (rememberMe) {
        await _saveAccountToList(username, password);
      }

      return null;
    } catch (e) {
      return "Connection error: $e";
    }
  }

  // =====================================================
  // MULTI-ACCOUNT STORAGE LOGIC
  // =====================================================
  Future<void> _saveAccountToList(String username, String password) async {
    String? jsonString = await _storage.read(key: _accountsKey);
    List<dynamic> accounts = jsonString != null ? jsonDecode(jsonString) : [];

    accounts.removeWhere((acc) => acc['username'] == username);
    accounts.insert(0, {'username': username, 'password': password});

    if (accounts.length > 6) {
      accounts = accounts.sublist(0, 6);
    }

    await _storage.write(key: _accountsKey, value: jsonEncode(accounts));
  }

  Future<List<Map<String, String>>> getSavedAccounts() async {
    String? jsonString = await _storage.read(key: _accountsKey);
    if (jsonString == null) return [];
    List<dynamic> decoded = jsonDecode(jsonString);
    return decoded.map((acc) => Map<String, String>.from(acc)).toList();
  }

  Future<void> removeAccount(String username) async {
    String? jsonString = await _storage.read(key: _accountsKey);
    if (jsonString != null) {
      List<dynamic> accounts = jsonDecode(jsonString);
      accounts.removeWhere((acc) => acc['username'] == username);
      await _storage.write(key: _accountsKey, value: jsonEncode(accounts));
    }
  }

  // =====================================================
  // GET PERSON ID
  // =====================================================
  Future<int?> fetchPersonId() async {
    try {
      String? cookies = await _storage.read(key: _cookieKey);
      if (cookies == null) return null;

      final headers = {
        "Cookie": cookies,
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      };

      // ✅ Uses Retry Logic here too
      final response = await _retryRequest(() => http.get(
        Uri.parse("$_baseUrl/PowerCampusSelfService/Registration/Schedule"),
        headers: headers,
      ));

      if (response == null || response.statusCode != 200) return null;

      final idRegExp = RegExp(r'id="hdnPersonId"[^>]*value="(\d+)"');
      final match = idRegExp.firstMatch(response.body);

      if (match != null) {
        final id = match.group(1);
        return int.parse(id!);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // =====================================================
  // GET LATEST PERIOD
  // =====================================================
  Future<Map<String, String>?> _getLatestPeriod(int personId) async {
    try {
      String? cookies = await _storage.read(key: _cookieKey);
      if (cookies == null) return null;

      final response = await _retryRequest(() => http.get(
        Uri.parse("$_periodsUrl/$personId"),
        headers: {
          "Accept": "application/json",
          "X-Requested-With": "XMLHttpRequest",
          "Cookie": cookies,
          "User-Agent": "Mozilla/5.0",
          "Referer": "$_baseUrl/PowerCampusSelfService/Registration/Schedule",
        },
      ));

      if (response == null || response.statusCode != 200) return null;
      if (response.body.contains("<!DOCTYPE html>")) return null;

      final decoded = jsonDecode(response.body);
      final List<dynamic> periods = decoded['data'] ?? [];

      if (periods.isNotEmpty) {
        final String latestValue = periods.first['value'];
        final parts = latestValue.split('/');
        return {"year": parts[0], "term": parts[1]};
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // =====================================================
  // FETCH SCHEDULE (Updated with Caching & Retry)
  // =====================================================
  Future<List<Map<String, dynamic>>?> fetchSchedule({
    required int personId,
    String? year,
    String? term,
    String session = "",
  }) async {
    try {
      String? cookies = await _storage.read(key: _cookieKey);

      // ✅ If offline/no cookies, try cache immediately
      if (cookies == null) {
        debugPrint("⚠️ No cookies found. Attempting to load offline cache...");
        return await _getCachedSchedule();
      }

      if (year == null || term == null) {
        final latest = await _getLatestPeriod(personId);
        year = latest?['year'] ?? "2026";
        term = latest?['term'] ?? "SPRG";
      }

      // ✅ Retry Logic: Tries 3 times before failing
      final response = await _retryRequest(() => http.post(
        Uri.parse(_scheduleUrl),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Cookie": cookies,
          "Referer": "$_baseUrl/PowerCampusSelfService/Registration/Schedule",
          "User-Agent": "Mozilla/5.0",
        },
        body: jsonEncode({
          "personId": personId,
          "yearTermSession": {"year": year, "term": term, "session": session}
        }),
      ));

      // ✅ Failure Case: If server fails, fallback to cache
      if (response == null || response.statusCode != 200) {
        debugPrint("⚠️ Server Error (${response?.statusCode}). Loading offline cache...");
        return await _getCachedSchedule();
      }

      dynamic decoded = jsonDecode(response.body);
      if (decoded is String) decoded = jsonDecode(decoded);

      final scheduleList = decoded['data']?['schedule'];
      if (scheduleList == null || scheduleList.isEmpty) return [];

      final sectionsRaw = scheduleList[0]['sections'];
      if (sectionsRaw == null) return [];

      List<Map<String, dynamic>> cleanSections = [];
      for (var group in sectionsRaw) {
        if (group is List) {
          for (var section in group) {
            cleanSections.add(_normalizeSection(section));
          }
        }
      }

      // ✅ Success Case: Save new data to Cache
      await _storage.write(key: _cacheKey, value: jsonEncode(cleanSections));

      return cleanSections;
    } catch (e) {
      // ✅ Exception Case: No internet? Load Cache.
      debugPrint("⚠️ Connection Error: $e. Loading offline cache...");
      return await _getCachedSchedule();
    }
  }

  // ✅ Helper: Load from Cache
  Future<List<Map<String, dynamic>>?> _getCachedSchedule() async {
    final String? cached = await _storage.read(key: _cacheKey);
    if (cached != null) {
      try {
        final List<dynamic> decoded = jsonDecode(cached);
        return decoded.map((e) => e as Map<String, dynamic>).toList();
      } catch (e) {
        debugPrint("Error reading cache: $e");
      }
    }
    return null;
  }

  // ✅ Helper: Retry Logic
  Future<http.Response?> _retryRequest(Future<http.Response> Function() request, {int retries = 3}) async {
    for (int i = 0; i < retries; i++) {
      try {
        return await request();
      } catch (e) {
        if (i == retries - 1) rethrow; // If last try fails, throw error
        await Future.delayed(Duration(milliseconds: 500 * (i + 1))); // Wait a bit before retrying
      }
    }
    return null;
  }

  // =====================================================
  // NORMALIZE SECTION
  // =====================================================
  Map<String, dynamic> _normalizeSection(Map<String, dynamic> section) {
    final scheduleInfo = (section['schedules'] is List && section['schedules'].isNotEmpty)
        ? section['schedules'][0]
        : null;

    final instructor = (section['instructors'] is List && section['instructors'].isNotEmpty)
        ? section['instructors'][0]
        : null;

    String rawType = (section['eventSubType'] ?? "LEC").toString().toLowerCase();
    String shortType = rawType.contains("lab") ? "LAB" : (rawType.contains("tut") ? "TUT" : "LEC");

    return {
      "id": section['id'],
      "courseCode": section['eventId'] ?? "",
      "courseName": (section['eventName'] ?? "").toString().trim(),
      "type": shortType,
      "section": section['section'] ?? "",
      "credits": section['credits'] ?? "0.00",
      "instructor": instructor?['fullName'] ?? "N/A",
      "day": scheduleInfo?['dayDesc'] ?? "",
      "room": scheduleInfo?['roomId'] ?? "",
      "building": scheduleInfo?['bldgName'] ?? "",
      "startTime": scheduleInfo?['startTime'] ?? "",
      "endTime": scheduleInfo?['endTime'] ?? "",
      "description": section['description'] ?? "No description available.",
      "seatsLeft": section['seatsLeft'] ?? 0,
      "maxSeats": section['maximumSeats'] ?? 0,
      "startDate": section['startDate'] ?? "",
      "endDate": section['endDate'] ?? "",
      "prerequisites": section['prerequisiteConditionList'] ?? [],
      "corequisites": section['corequisistes'] ?? [],
    };
  }

  // =====================================================
  // DEEP DETAILS
  // =====================================================
  Future<String?> fetchClassDetails(int sectionId) async {
    try {
      String? cookies = await _storage.read(key: _cookieKey);
      final url = "$_baseUrl/PowerCampusSelfService/Sections/$sectionId/false/undefined";

      // Also uses retry here
      final response = await _retryRequest(() => http.get(
          Uri.parse(url),
          headers: {
            "Cookie": cookies ?? "",
            "Accept": "application/json",
            "User-Agent": "Mozilla/5.0",
            "Referer": "$_baseUrl/PowerCampusSelfService/Registration/Schedule"
          }
      ));

      if (response == null || response.statusCode != 200) return null;

      dynamic decoded = jsonDecode(response.body);
      if (decoded is String) decoded = jsonDecode(decoded);

      if (decoded is Map<String, dynamic> && decoded['status'] == true && decoded['data'] != null) {
        return _normalizeDeepDetails(Map<String, dynamic>.from(decoded['data']));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  String _normalizeDeepDetails(Map<String, dynamic> data) {
    String instructorName = "TBA";
    if (data['instructors'] is List && (data['instructors'] as List).isNotEmpty) {
      instructorName = (data['instructors'][0]['fullName'] ?? "TBA").toString().trim();
    }

    String description = (data['description'] ?? "No description available.").toString().trim();
    Map<String, dynamic> schedule = (data['schedules'] is List && (data['schedules'] as List).isNotEmpty)
        ? data['schedules'][0]
        : {};

    return """
INSTRUCTOR:
$instructorName

COURSE DESCRIPTION:
$description

TIMING & LOCATION:
Day: ${schedule['dayDesc'] ?? 'TBA'}
Time: ${schedule['startTime'] ?? '--:--'} - ${schedule['endTime'] ?? '--:--'}
Location: ${schedule['bldgName'] ?? ''} - Room ${schedule['roomId'] ?? 'TBA'}

ENROLLMENT:
Seats Available: ${data['seatsLeft'] ?? 0} / ${data['maximumSeats'] ?? 0}

DATES:
Start: ${data['startDate'] ?? 'TBA'}
End: ${data['endDate'] ?? 'TBA'}
""".trim();
  }

  String _processCookies(String rawCookie) {
    List<String> cookies = rawCookie.split(RegExp(r',(?=\s*\w+=)'));
    return cookies.map((c) => c.split(';')[0].trim()).join('; ');
  }

  Future<Map<String, String>> getSavedCredentials() async {
    final accounts = await getSavedAccounts();
    if (accounts.isNotEmpty) {
      return {
        'username': accounts[0]['username'] ?? '',
        'password': accounts[0]['password'] ?? '',
      };
    }
    return {'username': '', 'password': ''};
  }

  Future<void> logout() async => await _storage.delete(key: _cookieKey);

  Future<String?> getCookies() async {
    return await _storage.read(key: _cookieKey);
  }
}