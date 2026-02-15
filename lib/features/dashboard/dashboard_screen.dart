import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../auth/login_screen.dart';
import 'class_details_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _auth = AuthService();
  List<Map<String, dynamic>> _allClasses = [];
  bool _loading = true;
  bool _ramadanMode = false;

  // ✅ NEW: View State
  bool _isWeeklyView = false;

  late PageController _pageController;
  final int _initialPage = 1000;
  int _focusedIndex = 1000;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _initialPage);
    _checkRamadanStatus();
    _loadData();
  }

  Color _getTypeColor(String type) {
    switch (type.toUpperCase()) {
      case 'LAB': return Colors.cyan;
      case 'TUT': return Colors.purpleAccent;
      case 'LEC':
      case 'LECT': return const Color(0xFF4b68ff);
      default: return const Color(0xFF4b68ff);
    }
  }

  void _checkRamadanStatus() {
    final now = DateTime.now();
    final start = DateTime(2026, 2, 17);
    final end = DateTime(2026, 3, 21);
    if (now.isAfter(start) && now.isBefore(end)) {
      setState(() => _ramadanMode = true);
    }
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    if (_allClasses.isEmpty) setState(() => _loading = true);

    // 1. Try to get ID (Network or Cache)
    int? detectedId = await _auth.fetchPersonId();

    // 2. If ID fails, try to load schedule from cache directly without ID
    // (This logic is handled inside fetchSchedule now if we pass dummy ID,
    // but better to just try fetching.)

    final scheduleData = await _auth.fetchSchedule(personId: detectedId ?? 0);

    if (mounted) {
      if (scheduleData != null) {
        setState(() {
          _allClasses = scheduleData;
          _loading = false;
        });
      } else {
        // Only logout if we have absolutely no data and no cache
        if (_allClasses.isEmpty) _logout();
      }
    }
  }

  // --- Filtering Logic ---
  List<Map<String, dynamic>> _getClassesForDayName(String dayName) {
    List<Map<String, dynamic>> filtered = _allClasses.where((item) {
      final classDay = (item['day'] ?? "").toString().toLowerCase();
      return classDay == dayName.toLowerCase() || classDay.startsWith(dayName.toLowerCase().substring(0, 3));
    }).toList();

    filtered.sort((a, b) {
      final startA = _parseTime(a['startTime'] ?? "00:00");
      final startB = _parseTime(b['startTime'] ?? "00:00");
      return startA.compareTo(startB);
    });

    if (_ramadanMode) filtered = _adjustRamadanTiming(filtered);
    return filtered;
  }

  int _parseTime(String time) {
    try {
      String cleanedTime = time.trim().toUpperCase();
      bool isPM = cleanedTime.contains("PM");
      bool isAM = cleanedTime.contains("AM");
      String digitsOnly = cleanedTime.replaceAll(RegExp(r'[A-Z\s]'), '');
      List<String> parts = digitsOnly.split(":");
      int h = int.tryParse(parts[0]) ?? 0;
      int m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      if (isPM && h != 12) h += 12;
      if (isAM && h == 12) h = 0;
      return h * 60 + m;
    } catch (e) { return 0; }
  }

  List<Map<String, dynamic>> _adjustRamadanTiming(List<Map<String, dynamic>> classes) {
    return classes.map((item) {
      String start = (item['startTime'] ?? "").replaceAll(RegExp(r'\s?[AP]M'), '').trim();
      if (start.startsWith('0')) start = start.substring(1);
      String end = (item['endTime'] ?? "").replaceAll(RegExp(r'\s?[AP]M'), '').trim();
      if (end.startsWith('0')) end = end.substring(1);

      String newStart = item['startTime'];
      String newEnd = item['endTime'];

      // Nile University Ramadan Logic
      if (start == "8:30") { newStart = "8:30 AM"; newEnd = (end == "9:20") ? "9:10 AM" : "10:00 AM"; }
      else if (start == "9:30") { newStart = "9:20 AM"; newEnd = (end == "10:20") ? "10:00 AM" : "10:50 AM"; }
      else if (start == "10:30") { newStart = "10:10 AM"; newEnd = (end == "11:20") ? "10:50 AM" : "11:40 AM"; }
      else if (start == "11:30") { newStart = "11:00 AM"; newEnd = (end == "12:20") ? "11:40 AM" : "12:30 PM"; }
      else if (start == "12:30") { newStart = "11:50 AM"; newEnd = (end == "1:20" || end == "13:20") ? "12:30 PM" : "1:20 PM"; }
      else if (start == "1:30" || start == "13:30") { newStart = "12:40 PM"; newEnd = (end == "2:20" || end == "14:20") ? "1:20 PM" : "2:10 PM"; }
      else if (start == "2:30" || start == "14:30") { newStart = "1:30 PM"; newEnd = (end == "3:20" || end == "15:20") ? "2:10 PM" : "3:00 PM"; }
      else if (start == "3:30" || start == "15:30") { newStart = "2:20 PM"; newEnd ="3:00 PM"; }

      return {...item, 'startTime': newStart, 'endTime': newEnd};
    }).toList();
  }

  void _logout() async {
    await _auth.logout();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF272727) : const Color(0xFFF6F4F0);
    final textColor = isDark ? const Color(0xFFF6F4F0) : const Color(0xFF272727);
    final headerColor = isDark ? const Color(0xFF333333) : Colors.white;

    // Dates for Day View
    final selectedDate = DateTime.now().add(Duration(days: _focusedIndex - _initialPage));
    final isToday = DateFormat('yyyyMMdd').format(selectedDate) == DateFormat('yyyyMMdd').format(DateTime.now());
    final todaysClasses = _getClassesForDayName(DateFormat('EEEE').format(selectedDate));

    final String summaryText = todaysClasses.isEmpty
        ? "No classes today, enjoy!"
        : "You have ${todaysClasses.length} slots for ${isToday ? 'today' : 'this day'}.";

    return Scaffold(
      backgroundColor: bgColor,
      // Only show FAB in Day View
      floatingActionButton: (!_isWeeklyView && _focusedIndex != _initialPage)
          ? FloatingActionButton.extended(
        onPressed: () => _pageController.animateToPage(_initialPage, duration: const Duration(milliseconds: 500), curve: Curves.easeInOut),
        backgroundColor: const Color(0xFF4b68ff),
        icon: const Icon(Icons.today, color: Colors.white),
        label: const Text("Today", style: TextStyle(color: Colors.white)),
      )
          : null,
      body: Column(
        children: [
          // --- HEADER ---
          Container(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 25),
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
            ),
            child: Column(
              children: [
                if (_ramadanMode) ...[
                  const Text("🌙 Ramadan Kareem Mostafa! ✨", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    const CircleAvatar(radius: 22, backgroundColor: Color(0xFF4b68ff), child: Text("M", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_isWeeklyView ? "Weekly Schedule" : summaryText, style: TextStyle(color: textColor.withOpacity(0.6), fontSize: 12)),
                          Text("Mostafa", style: TextStyle(color: textColor, fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    // ✅ View Toggle Button
                    IconButton(
                      icon: Icon(_isWeeklyView ? Icons.view_day_outlined : Icons.calendar_view_week, size: 26, color: const Color(0xFF4b68ff)),
                      onPressed: () => setState(() => _isWeeklyView = !_isWeeklyView),
                    ),
                    IconButton(icon: Icon(Icons.logout, size: 20, color: isDark ? Colors.white70 : Colors.black87), onPressed: _logout),
                  ],
                ),

                // Hide DatePicker in Weekly View
                if (!_isWeeklyView) ...[
                  const SizedBox(height: 25),
                  _buildDatePicker(textColor, selectedDate, isToday),
                ],
              ],
            ),
          ),

          // --- BODY ---
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _isWeeklyView
                ? _buildWeeklyView(textColor, isDark) // ✅ Option D
                : RefreshIndicator( // ✅ Option B (Cache is handled in AuthService)
              onRefresh: _loadData,
              color: const Color(0xFF4b68ff),
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _focusedIndex = index),
                itemBuilder: (context, index) {
                  final pageDate = DateTime.now().add(Duration(days: index - _initialPage));
                  final classes = _getClassesForDayName(DateFormat('EEEE').format(pageDate));
                  return _buildClassList(classes, textColor, isDark, pageDate);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- WIDGETS ---

  // ✅ New Weekly View Widget
  Widget _buildWeeklyView(Color textColor, bool isDark) {
    final days = ["Saturday", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday"];

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: days.length,
      itemBuilder: (context, index) {
        final dayName = days[index];
        final dayClasses = _getClassesForDayName(dayName);

        if (dayClasses.isEmpty) return const SizedBox.shrink(); // Hide empty days

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 10, bottom: 10, top: 10),
              child: Text(dayName, style: TextStyle(color: textColor.withOpacity(0.5), fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            ...dayClasses.map((item) => _buildClassCard(item, textColor, isDark, DateTime.now(), compact: true)),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }

  Widget _buildDatePicker(Color textColor, DateTime selectedDate, bool isToday) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(icon: Icon(Icons.chevron_left, color: textColor.withOpacity(0.7)), onPressed: () => _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut)),
        Column(
          children: [
            Text(isToday ? "Today" : DateFormat('EEEE').format(selectedDate), style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 18)),
            Text(DateFormat('MMM d').format(selectedDate), style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 14)),
          ],
        ),
        IconButton(icon: Icon(Icons.chevron_right, color: textColor.withOpacity(0.7)), onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut)),
      ],
    );
  }

  Widget _buildClassList(List<Map<String, dynamic>> classes, Color textColor, bool isDark, DateTime pageDate) {
    if (classes.isEmpty) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(height: 400, child: Center(child: Text("No classes", style: TextStyle(color: textColor.withOpacity(0.4))))),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: classes.length,
      itemBuilder: (context, idx) => _buildClassCard(classes[idx], textColor, isDark, pageDate),
    );
  }

  Widget _buildClassCard(Map<String, dynamic> item, Color textColor, bool isDark, DateTime pageDate, {bool compact = false}) {
    final now = DateTime.now();
    final currentMinutes = now.hour * 60 + now.minute;
    final start = _parseTime(item['startTime']);
    final end = _parseTime(item['endTime']);

    // Live logic only applies in Daily view for "Today"
    final bool isToday = DateFormat('yyyyMMdd').format(pageDate) == DateFormat('yyyyMMdd').format(now);
    final bool isLive = !compact && isToday && currentMinutes >= start && currentMinutes < end;

    final Color typeColor = _getTypeColor(item['type'] ?? "LEC");

    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ClassDetailsScreen(classData: item))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 15),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF333333) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: isLive ? Border.all(color: Colors.green, width: 2) : null,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 15, offset: const Offset(0, 5))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      _buildBadge(item['courseCode'] ?? "N/A", const Color(0xFF4b68ff)),
                      const SizedBox(width: 8),
                      _buildBadge(item['type'] ?? "LEC", typeColor),
                      if (isLive) ...[const SizedBox(width: 8), _buildBadge("LIVE", Colors.green)],
                    ],
                  ),
                  if (!compact) _buildTimeRow(item['startTime'], item['endTime'], textColor),
                ],
              ),
              const SizedBox(height: 15),
              Text(item['courseName'] ?? "Unknown Class", style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16)),

              if (compact) ...[
                const SizedBox(height: 10),
                _buildTimeRow(item['startTime'], item['endTime'], textColor.withOpacity(0.7)),
              ] else ...[
                const SizedBox(height: 15),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 16, color: textColor.withOpacity(0.5)),
                    const SizedBox(width: 5),
                    Text("${item['building'] ?? ''} - Room ${item['room'] ?? 'TBA'}", style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13)),
                  ],
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }

  Widget _buildTimeRow(String? start, String? end, Color textColor) {
    return Row(
      children: [
        Icon(Icons.access_time, size: 14, color: textColor.withOpacity(0.4)),
        const SizedBox(width: 5),
        Text("${start ?? '--:--'} - ${end ?? '--:--'}", style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 11)),
      ],
    );
  }
}