class ScriptSection {
  final String id;
  final int index;
  final String title;
  final String content;
  final String? purpose;
  final String? oneJob;
  final List<String> keyPhrases;

  // Local ownership tracking (0.0 – 1.0)
  double ownership;

  ScriptSection({
    required this.id,
    required this.index,
    required this.title,
    required this.content,
    this.purpose,
    this.oneJob,
    this.keyPhrases = const [],
    this.ownership = 0.0,
  });

  factory ScriptSection.fromJson(Map<String, dynamic> json) {
    return ScriptSection(
      id: json['id'] as String,
      index: json['index'] as int? ?? 0,
      title: json['title'] as String? ?? 'Section',
      content: json['content'] as String,
      purpose: json['purpose'] as String?,
      oneJob: json['oneJob'] as String?,
      keyPhrases: (json['keyPhrases'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'index': index,
        'title': title,
        'content': content,
        'purpose': purpose,
        'oneJob': oneJob,
        'keyPhrases': keyPhrases,
        'ownership': ownership,
      };
}

class Script {
  final String id;
  final String language;
  final String rawText;
  final List<ScriptSection> sections;

  Script({
    required this.id,
    required this.language,
    required this.rawText,
    required this.sections,
  });

  factory Script.fromJson(Map<String, dynamic> json) {
    final sections = (json['sections'] as List<dynamic>)
        .map((s) => ScriptSection.fromJson(s as Map<String, dynamic>))
        .toList();
    return Script(
      id: json['id'] as String,
      language: json['language'] as String? ?? 'en',
      rawText: json['rawText'] as String? ?? '',
      sections: sections,
    );
  }
}
