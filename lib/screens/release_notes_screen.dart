import 'package:flutter/material.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';

class ReleaseNotesScreen extends StatelessWidget {
  const ReleaseNotesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final releases = [
      {
        'version': 'v1.1.0',
        'date': 'June 2026',
        'features': [
          'Added native Android Home Screen Widget',
          'Introduced interactive First-Time User Guides',
          'Unified color scheme for all modes (White and Blue)',
          'Auto-cancel schedules when deactivating modes',
          'Master reset button on dashboard',
        ]
      },
      {
        'version': 'v1.0.0',
        'date': 'May 2026',
        'features': [
          'Initial Release',
          'Smart Auto-Reply SMS',
          'Ride, Meeting, Work, Sleep, and Emergency Modes',
          'Custom Voice Commands',
          'Priority Contacts bypass',
          'Destination Tracking with OpenStreetMap',
        ]
      }
    ];

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        final activeMode = context.read<ModeManager>().activeMode;
        AdManager.showInterstitialAd(activeMode, () {
          if (context.mounted) Navigator.pop(context);
        });
      },
      child: LuxuryBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Release Notes', style: TextStyle(color: Color(0xFF1D263B), fontWeight: FontWeight.bold, fontFamily: 'serif')),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
        ),
        bottomNavigationBar: const AdBannerWidget(activeMode: null),
        body: ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: releases.length,
          itemBuilder: (context, index) {
                  final release = releases[index];
                  final isLatest = index == 0;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: LuxuryCard(
                      padding: const EdgeInsets.all(20),
                      borderRadius: 30,
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(
                                  release['version'] as String,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: isLatest ? const Color(0xFF1D263B) : const Color(0xFF707070),
                                  ),
                                ),
                                if (isLatest) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD2B48C).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text('CURRENT', style: TextStyle(color: Color(0xFFD2B48C), fontSize: 10, fontWeight: FontWeight.bold)),
                                  )
                                ]
                              ],
                            ),
                            Text(
                              release['date'] as String,
                              style: const TextStyle(color: Color(0xFF707070), fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ...(release['features'] as List<String>).map((feature) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• ', style: TextStyle(color: Color(0xFFD2B48C), fontWeight: FontWeight.bold, fontSize: 16)),
                                Expanded(
                                  child: Text(
                                    feature,
                                    style: const TextStyle(color: Color(0xFF1D263B), height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                    ),
                  );
                },
        ),
      ),
      ),
    );
  }
}
