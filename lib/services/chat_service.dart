import '../core/network/api_client.dart';
import '../models/chat.dart';

class ChatService {
  ChatService(this._client);

  final ApiClient _client;

  Future<ChatAskResult> tanya({
    required String pertanyaan,
    String? sessionId,
  }) async {
    final data = await _client.postJson('/chat', data: {
      'pertanyaan': pertanyaan,
      'session_id': sessionId,
    });
    return ChatAskResult.fromJson(data);
  }

  Future<List<ChatSessionInfo>> histori() async {
    final raw = await _client.dio.get('/chat/histori');
    var data = raw.data;
    if (data is Map && data['data'] is List) {
      data = data['data'];
    }
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => ChatSessionInfo.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Future<List<ChatMessageItem>> detailSesi(String sessionId) async {
    final data = await _client.getJson('/chat/sesi/$sessionId');
    final payload =
        data['data'] is Map ? Map<String, dynamic>.from(data['data'] as Map) : data;
    final session = Map<String, dynamic>.from(payload['session'] ?? payload);
    final raw = (session['messages'] ?? []) as List;
    return raw
        .whereType<Map>()
        .map((e) => ChatMessageItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> hapusSesi(String sessionId) async {
    await _client.deleteJson('/chat/sesi/$sessionId');
  }
}
