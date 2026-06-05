import 'package:flutter/material.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:personalproxy/helpers/user_guide_helper.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';

class PriorityContactsScreen extends StatefulWidget {
  const PriorityContactsScreen({super.key});

  @override
  State<PriorityContactsScreen> createState() => _PriorityContactsScreenState();
}

class _PriorityContactsScreenState extends State<PriorityContactsScreen> {
  List<Map<String, dynamic>> _contacts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadContacts();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UserGuideHelper.showGuideIfFirstTime(
        context: context,
        featureKey: 'contacts',
        title: 'Priority Contacts',
        description: 'Calls from these contacts will bypass your protection modes and ring normally. Use this for family and emergencies.',
        icon: Icons.star,
      );
    });
  }

  Future<void> _loadContacts() async {
    setState(() => _isLoading = true);
    final data = await DatabaseHelper.instance.getPriorityContacts();
    setState(() {
      _contacts = data;
      _isLoading = false;
    });
  }

  Future<void> _addContact() async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Add Priority Contact', style: TextStyle(color: Color(0xFF1D263B), fontFamily: 'serif', fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: Color(0xFF1D263B)),
                decoration: const InputDecoration(
                  labelText: 'Name',
                  labelStyle: TextStyle(color: Color(0xFF707070)),
                  hintText: 'e.g. Wife, Boss',
                  hintStyle: TextStyle(color: Color(0xFFE0E0E0)),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE0E0E0))),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF1D263B))),
                ),
              ),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Color(0xFF1D263B)),
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  labelStyle: TextStyle(color: Color(0xFF707070)),
                  hintText: '+91...',
                  hintStyle: TextStyle(color: Color(0xFFE0E0E0)),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE0E0E0))),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF1D263B))),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Color(0xFF707070)))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1D263B), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: () async {
                final name = nameController.text.trim();
                final phone = phoneController.text.trim();
                if (name.isNotEmpty && phone.isNotEmpty) {
                  await DatabaseHelper.instance.addPriorityContact(name, phone, 1);
                  if (mounted) Navigator.pop(context);
                  _loadContacts();
                }
              },
              child: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeContact(int id) async {
    await DatabaseHelper.instance.removePriorityContact(id);
    _loadContacts();
  }

  @override
  Widget build(BuildContext context) {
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
          title: const Text('Priority Contacts', style: TextStyle(color: Color(0xFF1D263B), fontWeight: FontWeight.bold, fontFamily: 'serif')),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _addContact,
          backgroundColor: const Color(0xFF1D263B),
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text('Add Contact', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        bottomNavigationBar: const AdBannerWidget(activeMode: null),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD2B48C))))
            : _contacts.isEmpty
                ? const Center(child: Text('No priority contacts added.', style: TextStyle(color: Color(0xFF707070))))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _contacts.length,
                    itemBuilder: (context, index) {
                      final contact = _contacts[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: LuxuryCard(
                          padding: EdgeInsets.zero,
                          borderRadius: 24,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFD2B48C).withOpacity(0.2),
                              child: const Icon(Icons.star, color: Color(0xFFD2B48C)),
                            ),
                            title: Text(contact['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
                            subtitle: Text(contact['phone'] as String, style: const TextStyle(color: Color(0xFF707070))),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              onPressed: () => _removeContact(contact['id'] as int),
                            ),
                          ),
                        ),
                      ).animate(delay: (50 * index).ms).fade(duration: 400.ms, curve: Curves.easeOut).slideX(begin: 0.1, duration: 400.ms, curve: Curves.easeOut);
                    },
                  ),
      ),
      ),
    );
  }
}
