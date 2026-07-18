import '../entities/ai_conversation.dart';

abstract class AIConversationRepository {
  Future<void> save(AIConversation conversation);
  Future<void> update(AIConversation conversation);
  Future<AIConversation?> load(String id);
  Future<List<AIConversation>> list();
  Future<void> delete(String id);
  Future<void> deleteAll();
}
