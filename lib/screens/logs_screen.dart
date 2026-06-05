import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/services/contact_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';


class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  List<Map<String, dynamic>> _callLogs = [];
  bool _isLoading = true;
  late StreamSubscription _logUpdateSubscription;

  @override
  void initState() {
    super.initState();
    _refreshLogs();
    _listenToLogsUpdate();
  }

  @override
  void dispose() {
    _logUpdateSubscription.cancel();
    super.dispose();
  }

  Future<void> _refreshLogs() async {
    setState(() {
      _isLoading = true;
    });

    final logs = await DatabaseHelper.instance.getCallLogs();

    final Map<String, Map<String, dynamic>> grouped = {};
    for (var log in logs) {
      final phone = log['phone_number'] as String;
      if (grouped.containsKey(phone)) {
        grouped[phone]!['count'] = (grouped[phone]!['count'] as int) + 1;
      } else {
        grouped[phone] = {
          'phone_number': phone,
          'last_call_time': log['timestamp'],
          'count': 1,
          'contact_name': null,
        };
      }
    }

    // Fetch contact names in batch
    List<String> phoneNumbers = grouped.keys.toList();
    if (phoneNumbers.isNotEmpty) {
      Map<String, String> names = await ContactService.getContactNames(phoneNumbers);
      for (var phone in names.keys) {
        if (grouped.containsKey(phone)) {
          grouped[phone]!['contact_name'] = names[phone];
        }
      }
    }

    if (mounted) {
      setState(() {
        _callLogs = grouped.values.toList();
        _isLoading = false;
      });
    }
  }

  void _listenToLogsUpdate() {
    // When the background service processes a call, it fires 'call_logs_updated'
    _logUpdateSubscription = FlutterBackgroundService().on('call_logs_updated').listen((event) {
      if (mounted) {
        _refreshLogs();
      }
    });
  }

  Future<void> _clearLogs() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text('Clear Call History', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete all Call Assistant logs?',
          style: TextStyle(color: Colors.blueGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel', style: TextStyle(color: Colors.blueGrey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
            ),
            child: Text('Clear All', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await DatabaseHelper.instance.clearCallLogs();
      _refreshLogs();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Call history cleared successfully'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  String _formatDateTime(String isoStr) {
    try {
      final dateTime = DateTime.parse(isoStr).toLocal();
      final now = DateTime.now();

      final difference = now.difference(dateTime);

      if (difference.inDays == 0) {
        // Today, show time only
        final hour = dateTime.hour.toString().padLeft(2, '0');
        final minute = dateTime.minute.toString().padLeft(2, '0');
        return 'Today at $hour:$minute';
      } else if (difference.inDays == 1) {
        final hour = dateTime.hour.toString().padLeft(2, '0');
        final minute = dateTime.minute.toString().padLeft(2, '0');
        return 'Yesterday at $hour:$minute';
      } else {
        // Show date & time
        final day = dateTime.day.toString().padLeft(2, '0');
        final month = dateTime.month.toString().padLeft(2, '0');
        final year = dateTime.year;
        final hour = dateTime.hour.toString().padLeft(2, '0');
        final minute = dateTime.minute.toString().padLeft(2, '0');
        return '$day/$month/$year $hour:$minute';
      }
    } catch (_) {
      return isoStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LuxuryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'CALL HISTORY LOGS',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              color: Color(0xFF1D263B),
              fontFamily: 'serif',
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
          actions: [
            if (_callLogs.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_sweep, color: Color(0xFF1D263B)),
                tooltip: 'Clear History',
                onPressed: _clearLogs,
              ),
          ],
        ),
        body: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF8EB69B)),
                ),
              )
            : _callLogs.isEmpty
                ? _buildEmptyState()
                : _buildLogsList(),
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFFD2B48C).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.history_toggle_off,
              size: 72,
              color: Color(0xFFD2B48C),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'No Ride call history found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1D263B),
            ),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Call logs will appear here when auto SMS replies or urgent alerts trigger during Ride Mode.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF707070),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogsList() {
    final theme = Theme.of(context);
    return RefreshIndicator(
      color: theme.colorScheme.primary,
      backgroundColor: theme.cardColor,
      onRefresh: _refreshLogs,
      child: ListView.builder(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 120),
        itemCount: _callLogs.length,
        itemBuilder: (context, index) {
          final log = _callLogs[index];
          final String phoneNumber = log['phone_number'] as String;
          final String lastCallTime = log['last_call_time'] as String;
          final int count = log['count'] as int;
          final String? contactName = log['contact_name'] as String?;

          final bool isUrgent = count > 1;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LuxuryCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 24,
              child: Column(
                children: [
                  Row(
                    children: [
                      // Icon indicator depending on status
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isUrgent ? Colors.redAccent.withOpacity(0.1) : const Color(0xFFD2B48C).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isUrgent ? Icons.error : Icons.sms_failed,
                          color: isUrgent ? Colors.redAccent : const Color(0xFFD2B48C),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Log main details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contactName ?? phoneNumber,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1D263B),
                              ),
                            ),
                            if (contactName != null)
                              Text(
                                phoneNumber,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF707070),
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              _formatDateTime(lastCallTime),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF707070),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Call count badge
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isUrgent ? Colors.redAccent : const Color(0xFFD2B48C),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$count ${count == 1 ? "Call" : "Calls"}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isUrgent ? Colors.white : const Color(0xFF1D263B),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isUrgent ? 'URGENT ALERT' : 'AUTO-SMS SENT',
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                              color: isUrgent ? Colors.redAccent : const Color(0xFFD2B48C),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: Color(0xFFE0E0E0)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.call, color: Color(0xFFD2B48C)),
                        onPressed: () async {
                          final Uri uri = Uri(scheme: 'tel', path: phoneNumber);
                          await launchUrl(uri);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.message, color: Color(0xFFD2B48C)),
                        onPressed: () async {
                          final Uri uri = Uri(scheme: 'sms', path: phoneNumber);
                          await launchUrl(uri);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.chat, color: Color(0xFF1D263B)),
                        onPressed: () async {
                          final Uri uri = Uri.parse("https://wa.me/$phoneNumber");
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ).animate(delay: (50 * index).ms).fade(duration: 400.ms, curve: Curves.easeOut).slideX(begin: 0.1, duration: 400.ms, curve: Curves.easeOut);
        },
      ),
    );
  }
}
