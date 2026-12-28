import 'conversation_repository.dart';

ConversationRepository createPlatformConversationRepository() =>
    InMemoryConversationRepository();
