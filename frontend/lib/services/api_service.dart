import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/script.dart';

/// Change after deploy.
/// Local: http://127.0.0.1:8787
/// Production: https://blackout-memory.<subdomain>.workers.dev
const String kDefaultBaseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8787',
);

/// Optional early API key (never ship a real shared secret in a public client).
const String kApiKey = String.fromEnvironment('API_KEY', defaultValue: '');

class ApiService {
  final String baseUrl;
  ApiService({this.baseUrl = kDefaultBaseUrl});

  Map<String, String> get _headers {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (kApiKey.isNotEmpty) h['X-API-Key'] = kApiKey;
    return h;
  }

  Future<Script> createScript(String text, {String language = 'en', String? title}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/scripts'),
      headers: _headers,
      body: jsonEncode({
        'text': text,
        'language': language,
        if (title != null) 'title': title,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Failed to structure script (${res.statusCode}): ${res.body}');
    }
    return Script.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> frameSection(String content, {String language = 'en'}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/frame'),
      headers: _headers,
      body: jsonEncode({'content': content, 'language': language}),
    );
    if (res.statusCode != 200) {
      return {
        'purpose': 'Deliver cleanly',
        'oneJob': 'Own the intention',
        'keyPhrases': <String>[],
      };
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<String> blackout(String text, {double level = 0.35, int? seed}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/blackout'),
      headers: _headers,
      body: jsonEncode({'text': text, 'level': level, 'seed': seed}),
    );
    if (res.statusCode != 200) throw Exception('Blackout failed');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['blackedOut'] as String;
  }

  Future<Map<String, dynamic>> getFeedback({
    required String original,
    required String transcript,
    String? previousNote,
    String language = 'en',
    String? sectionId,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/feedback'),
      headers: _headers,
      body: jsonEncode({
        'original': original,
        'transcript': transcript,
        'previousNote': previousNote,
        'language': language,
        if (sectionId != null) 'sectionId': sectionId,
      }),
    );
    if (res.statusCode != 200) {
      return {
        'note': 'Keep the energy consistent through the whole section.',
        'ownershipDelta': 0.05,
      };
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Transcribe recorded audio (base64).
  Future<String> transcribeBase64(String audioBase64) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/transcribe'),
      headers: _headers,
      body: jsonEncode({'audioBase64': audioBase64}),
    );
    if (res.statusCode != 200) {
      throw Exception('Transcription failed (${res.statusCode}): ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['text'] as String? ?? '';
  }

  /// Transcribe from raw bytes (preferred for real recordings).
  Future<String> transcribeBytes(Uint8List bytes, {String filename = 'take.m4a'}) async {
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/transcribe'));
    if (kApiKey.isNotEmpty) request.headers['X-API-Key'] = kApiKey;
    request.files.add(http.MultipartFile.fromBytes(
      'audio',
      bytes,
      filename: filename,
    ));
    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('Transcription failed (${res.statusCode}): ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['text'] as String? ?? '';
  }

  /// Synthetic progress write (in-memory on worker until D1).
  Future<void> saveProgress({
    required String scriptId,
    String? sectionId,
    double ownership = 0,
    String? lastNote,
    String userId = 'synthetic-user-001',
  }) async {
    await http.post(
      Uri.parse('$baseUrl/api/progress'),
      headers: _headers,
      body: jsonEncode({
        'scriptId': scriptId,
        'sectionId': sectionId,
        'ownership': ownership,
        'lastNote': lastNote,
        'userId': userId,
      }),
    );
  }
}
