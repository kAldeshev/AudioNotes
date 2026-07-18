import '../../domain/entities/ai_conversation.dart';
import '../../domain/repositories/ai_conversation_repository.dart';
import '../datasources/conversation_local_datasource.dart';

class AIConversationRepositoryImpl implements AIConversationRepository {
  const AIConversationRepositoryImpl(this._datasource);

  final ConversationLocalDatasource _datasource;

  @override
  Future<void> save(AIConversation conversation) =>
      _datasource.save(conversation);

  @override
  Future<void> update(AIConversation conversation) =>
      _datasource.update(conversation);

  @override
  Future<AIConversation?> load(String id) => _datasource.load(id);

  @override
  Future<List<AIConversation>> list() => _datasource.list();

  @override
  Future<void> delete(String id) => _datasource.delete(id);

  @override
  Future<void> deleteAll() => _datasource.deleteAll();
}
