import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/script.dart';

/// Change this after you deploy the Worker.
/// Local: http://127.0.0.1:8787
/// Production: https://blackout-memory.<your-subdomain>.workers.dev
const String kDefaultBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8787',
);

class ApiService {
  final String baseUrl;
  ApiService({this.baseUrl = kDefaultBaseUrl});

  Future<Script> createScript(String text, {String language = 'en'}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/scripts'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text, 'language': language}),
    );
    if (res.statusCode != 200) {
      throw Exception('Failed to structure script: ${res.body}');
    }
    return Script.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> frameSection(String content, {String language = 'en'}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/frame'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'content': content, 'language': language}),
    );
    if (res.statusCode != 200) {
      return {'purpose': 'Deliver cleanly', 'oneJob': 'Own the intention', 'keyPhrases': <String>[]};
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<String> blackout(String text, {double level = 0.35, int? seed}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/blackout'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text, 'level': level, 'seed': seed}),
    );
    if (res.statusCode != 200) throw Exception('Blackout failed');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['blackedOut'] as String;
  }

  Future<String> getFeedback({
    required String original,
    required String transcript,
    String? previousNote,
    String language = 'en',
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/feedback'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'original': original,
        'transcript': transcript,
        'previousNote': previousNote,
        'language': language,
      }),
    );
    if (res.statusCode != 200) {
      return 'Keep the energy consistent through the whole section.';
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['note'] as String? ?? 'Focus on the intention.';
  }

  /// For real audio later. Currently accepts base64.
  Future<String> transcribeBase64(String audioBase64) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/transcribe'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'audioBase64': audioBase64}),
    );
    if (res.statusCode != 200) throw Exception('Transcription failed: ${res.body}');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['text'] as String? ?? '';
  }
}
