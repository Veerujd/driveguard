import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

class ContactService {
  static Future<String?> getContactName(String phoneNumber) async {
    try {
      if (await Permission.contacts.request().isGranted) {
        // flutter_contacts 2.1.0 API
        List<Contact> contacts = await FlutterContacts.getAll(properties: {ContactProperty.phone});
        
        // Clean the incoming phone number to easily match
        String cleanNumber = phoneNumber.replaceAll(RegExp(r'\D'), '');
        
        for (var contact in contacts) {
          for (var phone in contact.phones) {
            String contactPhoneClean = phone.number.replaceAll(RegExp(r'\D'), '');
            // Match the last 10 digits as a basic match heuristic
            if (contactPhoneClean.length >= 10 && cleanNumber.length >= 10) {
              if (contactPhoneClean.substring(contactPhoneClean.length - 10) == 
                  cleanNumber.substring(cleanNumber.length - 10)) {
                return contact.displayName;
              }
            } else if (contactPhoneClean == cleanNumber) {
              return contact.displayName;
            }
          }
        }
      }
    } catch (e) {
      print('Error fetching contact name: $e');
    }
    return null;
  }

  static Future<Map<String, String>> getContactNames(List<String> phoneNumbers) async {
    Map<String, String> results = {};
    try {
      if (await Permission.contacts.request().isGranted) {
        List<Contact> contacts = await FlutterContacts.getAll(properties: {ContactProperty.phone});
        
        for (String phoneNum in phoneNumbers) {
          String cleanNumber = phoneNum.replaceAll(RegExp(r'\D'), '');
          for (var contact in contacts) {
            bool found = false;
            for (var phone in contact.phones) {
              String contactPhoneClean = phone.number.replaceAll(RegExp(r'\D'), '');
              if (contactPhoneClean.length >= 10 && cleanNumber.length >= 10) {
                if (contactPhoneClean.substring(contactPhoneClean.length - 10) == 
                    cleanNumber.substring(cleanNumber.length - 10)) {
                  results[phoneNum] = contact.displayName ?? 'Unknown';
                  found = true;
                  break;
                }
              } else if (contactPhoneClean == cleanNumber) {
                results[phoneNum] = contact.displayName ?? 'Unknown';
                found = true;
                break;
              }
            }
            if (found) break;
          }
        }
      }
    } catch (e) {
      print('Error fetching contact names: $e');
    }
    return results;
  }
}
