import 'conversation_models.dart';
import 'conversation_repository_stub.dart'
    if (dart.library.io) 'conversation_repository_io.dart';

abstract class ConversationRepository {
  Future<List<Conversation>> loadAll();
  Future<void> save(Conversation conversation);
  Future<void> delete(String conversationId);
}

ConversationRepository createConversationRepository() =>
    createPlatformConversationRepository();

/// Web and test fallback repository storing conversations in memory.
class InMemoryConversationRepository implements ConversationRepository {
  final Map<String, Conversation> _store = {};

  @override
  Future<List<Conversation>> loadAll() async {
    final list = _store.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<void> save(Conversation conversation) async {
    _store[conversation.id] = conversation;
  }

  @override
  Future<void> delete(String conversationId) async {
    _store.remove(conversationId);
  }
}
