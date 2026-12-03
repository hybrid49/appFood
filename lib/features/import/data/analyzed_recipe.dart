import '../../../shared/models/info_provenance.dart';
import '../../../shared/models/recipe.dart';

class AnalyzedTime {
  const AnalyzedTime({this.minutes, this.confidence});

  final int? minutes;
  final String? confidence;
}

class AnalyzedServings {
  const AnalyzedServings({this.value, this.confidence});

  final int? value;
  final String? confidence;
}

class AnalyzedRecipe {
  const AnalyzedRecipe({
    required this.title,
    this.description,
    required this.servings,
    required this.preparationTime,
    required this.cookingTime,
    required this.ingredients,
    required this.steps,
    required this.notes,
    this.sourcePlatform,
    this.sourceUrl,
    required this.audioAvailable,
    required this.videoAnalyzed,
    required this.transcriptionAvailable,
    required this.warnings,
  });

  final String title;
  final String? description;
  final AnalyzedServings servings;
  final AnalyzedTime preparationTime;
  final AnalyzedTime cookingTime;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final List<String> notes;
  final String? sourcePlatform;
  final String? sourceUrl;
  final bool audioAvailable;
  final bool videoAnalyzed;
  final bool transcriptionAvailable;
  final List<String> warnings;

  factory AnalyzedRecipe.fromJson(Map<String, dynamic> json) {
    final source = json['source'];
    final analysis = json['analysis'];
    final sourceMap = source is Map ? Map<String, dynamic>.from(source) : null;
    final analysisMap =
        analysis is Map ? Map<String, dynamic>.from(analysis) : null;

    final ingredients = <RecipeIngredient>[];
    for (final raw in (json['ingredients'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final name = (map['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      final unit = (map['unit'] as String?)?.trim();
      final amount = (map['quantity'] as num?)?.toDouble() ??
          (map['amount'] as num?)?.toDouble();
      final confidence = _confidence(map['confidence']);
      final provenance = _provenance(map['source'] ?? map['provenance']);
      ingredients.add(
        RecipeIngredient(
          name: name,
          original: _original(name, amount, unit),
          amount: amount,
          unit: unit == null || unit.isEmpty ? null : unit,
          confidence: confidence,
          provenance: provenance,
          timestampSeconds: (map['timestamp'] as num?)?.toInt(),
        ),
      );
    }

    final steps = <RecipeStep>[];
    var order = 1;
    for (final raw in (json['steps'] as List?) ?? const []) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final text = (map['description'] as String? ?? map['step'] as String? ?? '')
          .trim();
      if (text.isEmpty) continue;
      final temperature = (map['temperature'] as String?)?.trim();
      steps.add(
        RecipeStep(
          number: (map['order'] as num?)?.toInt() ?? order,
          step: text,
          durationMinutes: (map['duration'] as num?)?.toInt(),
          temperature:
              temperature == null || temperature.isEmpty ? null : temperature,
          confidence: _confidence(map['confidence']),
          provenance: _provenance(map['source'] ?? map['provenance']),
          timestampSeconds: (map['timestamp'] as num?)?.toInt(),
        ),
      );
      order++;
    }

    final servingsMap = json['servings'];
    final prepMap = json['preparationTime'];
    final cookMap = json['cookingTime'];

    return AnalyzedRecipe(
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? (json['title'] as String).trim()
          : 'Recette Instagram',
      description: _nullableText(json['description']),
      servings: _servings(servingsMap),
      preparationTime: _time(prepMap),
      cookingTime: _time(cookMap),
      ingredients: ingredients,
      steps: steps,
      notes: _strings(json['notes']),
      sourcePlatform: sourceMap?['platform'] as String?,
      sourceUrl: sourceMap?['url'] as String?,
      audioAvailable: analysisMap?['audioAvailable'] as bool? ?? false,
      videoAnalyzed: analysisMap?['videoAnalyzed'] as bool? ?? false,
      transcriptionAvailable:
          analysisMap?['transcriptionAvailable'] as bool? ?? false,
      warnings: [
        ..._strings(analysisMap?['warnings']),
        ..._strings(json['notes']).where((n) => n.isNotEmpty),
      ],
    );
  }

  static AnalyzedServings _servings(Object? raw) {
    if (raw is! Map) return const AnalyzedServings();
    final map = Map<String, dynamic>.from(raw);
    return AnalyzedServings(
      value: (map['value'] as num?)?.toInt(),
      confidence: _confidence(map['confidence']),
    );
  }

  static AnalyzedTime _time(Object? raw) {
    if (raw is! Map) return const AnalyzedTime();
    final map = Map<String, dynamic>.from(raw);
    return AnalyzedTime(
      minutes: (map['minutes'] as num?)?.toInt(),
      confidence: _confidence(map['confidence']),
    );
  }

  static String? _confidence(Object? raw) {
    final value = raw?.toString();
    if (value == null || !InfoProvenance.allowedConfidence.contains(value)) {
      return null;
    }
    return value;
  }

  static String? _provenance(Object? raw) {
    switch (raw?.toString()) {
      case 'description':
      case 'audio':
      case 'video':
      case 'inferred':
        return raw.toString();
      default:
        return null;
    }
  }

  static String? _nullableText(Object? raw) {
    final text = raw?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static List<String> _strings(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
  }

  static String _original(String name, double? amount, String? unit) {
    if (amount == null) return name;
    final shown = amount == amount.roundToDouble()
        ? amount.round().toString()
        : amount.toString();
    final cleanUnit = unit?.trim() ?? '';
    if (cleanUnit.isEmpty) return '$shown $name';
    return '$shown $cleanUnit $name';
  }
}
