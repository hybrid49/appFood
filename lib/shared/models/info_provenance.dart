/// Confiance qualitative. Ce n'est pas une probabilité.
class InfoProvenance {
  InfoProvenance._();

  static const explicit = 'explicit';
  static const observed = 'observed';
  static const inferred = 'inferred';
  static const unavailable = 'unavailable';

  static const allowedConfidence = {
    explicit,
    observed,
    inferred,
    unavailable,
  };

  static bool isUncertain(String? confidence) {
    return confidence == observed ||
        confidence == inferred ||
        confidence == unavailable;
  }

  static String? sourceLabel(String? provenance) {
    switch (provenance) {
      case 'description':
        return 'Description Instagram';
      case 'audio':
        return 'Audio';
      case 'video':
        return 'Vidéo';
      case 'inferred':
        return 'Déduction IA';
      default:
        return null;
    }
  }

  static String? confidenceLabel(String? confidence) {
    switch (confidence) {
      case explicit:
        return 'Mentionné';
      case observed:
        return 'Observé';
      case inferred:
        return 'Incertain';
      case unavailable:
        return 'Non disponible';
      default:
        return null;
    }
  }
}
