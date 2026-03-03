import 'package:zt_lib_chat/src/chat/domain/contacts_repository.dart';
import 'package:zt_lib_chat/src/chat/domain/chat_contact.dart';


/// Fetches all contacts (travellers + guides) in parallel.
///
/// ```dart
/// final usecase = FetchContactsUseCase(repository);
/// final contacts = await usecase.execute();
/// ```
class FetchContactsUseCase {
  final ContactsRepository _repository;

  const FetchContactsUseCase(this._repository);

  Future<List<ChatContact>> execute({
    String? filter,
    int? page,
    int? limit,
  }) async {
    final results = await Future.wait([
      _repository.fetchTravellers(filter: filter, page: page, limit: limit),
      _repository.fetchGuides(page: page, limit: limit),
    ]);

    return [...results[0], ...results[1]];
  }
}
