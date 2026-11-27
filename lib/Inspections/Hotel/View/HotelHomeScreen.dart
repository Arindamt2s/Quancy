import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';
import 'package:quincy/Inspections/Hotel/View/HotelIncompleteListScreen.dart';
import 'package:quincy/Inspections/Hotel/View/HotelPermitListScreen.dart';
import 'package:quincy/Inspections/Hotel/View/HotelScheduleListScreen.dart';

/// Entry point for Hotel (open this from the Dashboard tile).
class HotelHomeScreen extends StatelessWidget {
  const HotelHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    Widget tile(IconData icon, Color color, String title, String subtitle, Widget screen) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => open(screen),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kBbaCardBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: color, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: kBbaTextDark)),
                          const SizedBox(height: 2),
                          Text(subtitle,
                              style: const TextStyle(fontSize: 13, color: kBbaTextMuted)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: kBbaTextMuted),
                  ],
                ),
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: kBbaBackground,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text('Hotel', style: TextStyle(fontWeight: FontWeight.bold)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [kBbaPrimaryLight, kBbaPrimary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          tile(Icons.add_business_outlined, kBbaPrimary, 'New Inspection',
              'Pick a permit and start an inspection', const HotelPermitListScreen()),
          tile(Icons.event_note_outlined, const Color(0xFF5E35B1), 'Scheduled Inspections',
              'Start an inspection from a schedule', const HotelScheduleListScreen()),
          tile(Icons.pending_actions, Colors.amber.shade800, 'Incomplete Inspections',
              'Continue a saved inspection', const HotelIncompleteListScreen()),
        ],
      ),
    );
  }
}
