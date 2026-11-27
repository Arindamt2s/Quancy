import 'package:flutter/material.dart';

import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtIncompleteListScreen.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtPermitListScreen.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtScheduleListScreen.dart';
import 'package:quincy/Inspections/BodyArtBuilding/View/BuildingBodyArtUi.dart';

/// Entry point for Body Art Building (open this from the Dashboard tile).
class BuildingBodyArtHomeScreen extends StatelessWidget {
  const BuildingBodyArtHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      backgroundColor: kBbaBackground,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text('Body Art Building',
            style: TextStyle(fontWeight: FontWeight.bold)),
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
          _Tile(
            icon: Icons.add_business_outlined,
            color: kBbaPrimary,
            title: 'New Inspection',
            subtitle: 'Pick a permit and start an inspection',
            onTap: () => open(const BuildingBodyArtPermitListScreen()),
          ),
          _Tile(
            icon: Icons.event_note_outlined,
            color: const Color(0xFF5E35B1),
            title: 'Scheduled Inspections',
            subtitle: 'Start an inspection from a schedule',
            onTap: () => open(const BuildingBodyArtScheduleListScreen()),
          ),
          _Tile(
            icon: Icons.pending_actions,
            color: Colors.amber.shade800,
            title: 'Incomplete Inspections',
            subtitle: 'Continue a saved inspection',
            onTap: () => open(const BuildingBodyArtIncompleteListScreen()),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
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
                            color: kBbaTextDark,
                          )),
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
  }
}
