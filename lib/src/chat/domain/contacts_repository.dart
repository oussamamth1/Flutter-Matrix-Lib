import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';

/// Abstract contract for fetching contacts.
///
/// Implemented by [ContactsRepositoryImpl] in the data layer.
/// Consumed by use cases in the domain layer.
abstract class ContactsRepository {
  /// Fetch all travellers, optionally filtered by [filter] string.
  Future<List<ChatContact>> fetchTravellers({
    String? filter,
    int? page,
    int? limit,
  });

  /// Fetch all tourist guides.
  Future<List<ChatContact>> fetchGuides({
    int? page,
    int? limit,
  });
}
