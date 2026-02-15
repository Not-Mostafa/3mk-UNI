import 'package:flutter/material.dart';
import '../../services/auth_service.dart';

class ClassDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> classData;

  const ClassDetailsScreen({super.key, required this.classData});

  @override
  State<ClassDetailsScreen> createState() => _ClassDetailsScreenState();
}

class _ClassDetailsScreenState extends State<ClassDetailsScreen> {
  final AuthService _auth = AuthService();

  String? _extraDetails;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadExtraDetails();
  }

  void _loadExtraDetails() async {
    final int sectionId = widget.classData['id'];
    final details = await _auth.fetchClassDetails(sectionId);

    if (mounted) {
      setState(() {
        _extraDetails = details;
        _loading = false;
      });
    }
  }

  // 🔹 Seat logic (UNCHANGED)
  String _getSeatStat(bool wantCapacity) {
    if (_extraDetails == null) return "0";
    try {
      final line = _extraDetails!.split('\n').firstWhere(
            (l) => l.contains("Seats Available"),
        orElse: () => "",
      );
      if (line.isEmpty) return "0";

      final parts = line.split(':').last.split('/');
      return wantCapacity ? parts.last.trim() : parts.first.trim();
    } catch (e) {
      return "0";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF272727) : const Color(0xFFF6F4F0);
    final textColor = isDark ? const Color(0xFFF6F4F0) : const Color(0xFF272727);
    final cardColor = isDark ? const Color(0xFF333333) : Colors.white;

    final data = widget.classData;
    final courseName = data['courseName'] ?? "Unknown";
    final courseCode = data['courseCode'] ?? "";
    final credits = data['credits'] ?? "0";
    final instructor = data['instructor'] ?? "TBA";
    final startTime = data['startTime'] ?? "";
    final endTime = data['endTime'] ?? "";
    final room = data['room'] ?? "N/A";
    final building = data['building'] ?? "N/A";

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Class Details",
          style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // 🔵 HEADER CARD
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF4b68ff), Color(0xFF3a54d6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4b68ff).withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _badge(courseCode, Colors.white.withOpacity(0.2), Colors.white),
                      _badge("$credits Credits", Colors.white, const Color(0xFF4b68ff)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    courseName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Section ${data['section'] ?? '01'} • ${data['type'] ?? ''}",
                    style: TextStyle(color: Colors.white.withOpacity(0.8)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            if (_loading)
              const Center(
                child: CircularProgressIndicator(color: Color(0xFF4b68ff)),
              )
            else ...[

              // 🟢 SEATS INFO
              Row(
                children: [
                  Expanded(
                    child: _infoCard(
                        "Remaining",
                        _getSeatStat(false),
                        Icons.event_seat,
                        Colors.green,
                        cardColor,
                        textColor),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _infoCard(
                        "Capacity",
                        _getSeatStat(true),
                        Icons.groups,
                        Colors.blue,
                        cardColor,
                        textColor),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _infoCard(
                        "Waitlist",
                        "0",
                        Icons.hourglass_empty,
                        Colors.orange,
                        cardColor,
                        textColor),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // ✅ LOGISTICS (MOVED ABOVE)
              Text(
                "Logistics",
                style: TextStyle(
                    color: textColor.withOpacity(0.5),
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    _row(Icons.person, instructor, textColor,
                        sub: "Primary Instructor"),
                    const Divider(),
                    _row(Icons.access_time, "$startTime - $endTime", textColor),
                    const Divider(),
                    _row(Icons.location_on, building, textColor,
                        sub: "Room $room"),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // ✅ COURSE INFORMATION (ONLY DESCRIPTION)
              Text(
                "Course Information",
                style: TextStyle(
                    color: textColor.withOpacity(0.5),
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  data['description'] ?? "No description available.",
                  style: TextStyle(
                    color: textColor.withOpacity(0.8),
                    height: 1.6,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // 🔹 UI HELPERS

  Widget _badge(String text, Color bg, Color textCol) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration:
      BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(
        text,
        style: TextStyle(
            color: textCol, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Widget _infoCard(
      String title, String val, IconData icon, Color acc, Color bg, Color txt) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration:
      BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Icon(icon, color: acc, size: 26),
          const SizedBox(height: 8),
          Text(val,
              style: TextStyle(
                  color: txt,
                  fontWeight: FontWeight.bold,
                  fontSize: 18)),
          Text(title,
              style:
              TextStyle(color: txt.withOpacity(0.4), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String txt, Color textColor, {String? sub}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF4b68ff).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: const Color(0xFF4b68ff), size: 18),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(txt,
                    style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 14)),
                if (sub != null)
                  Text(sub,
                      style: TextStyle(
                          color: textColor.withOpacity(0.4),
                          fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
