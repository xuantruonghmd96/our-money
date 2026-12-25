import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final contactsProvider = Provider<ContactsReader>(
  (ref) => const AndroidContacts(),
);

abstract interface class ContactsReader {
  Future<List<String>?> names({bool request = false});
}

class AndroidContacts implements ContactsReader {
  const AndroidContacts();

  static const _channel = MethodChannel('our_money/contacts');

  @override
  Future<List<String>?> names({bool request = false}) =>
      _channel.invokeListMethod<String>(request ? 'request' : 'names');
}
