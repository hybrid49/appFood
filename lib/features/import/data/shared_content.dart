enum SharedContentType { text, url, image, video, mixed, unknown }

class SharedContent {
  const SharedContent({
    this.id,
    this.text,
    this.subject,
    this.uri,
    this.mimeType,
    this.localFilePath,
    this.copyError,
    this.type = SharedContentType.unknown,
  });

  final String? id;
  final String? text;
  final String? subject;
  final Uri? uri;
  final String? mimeType;
  final String? localFilePath;
  final String? copyError;
  final SharedContentType type;

  bool get hasText => text != null && text!.trim().isNotEmpty;
  bool get hasFile => localFilePath != null && localFilePath!.isNotEmpty;
  bool get isVideoMime =>
      mimeType != null && mimeType!.toLowerCase().startsWith('video/');
  bool get isImageMime =>
      mimeType != null && mimeType!.toLowerCase().startsWith('image/');

  factory SharedContent.fromMap(Map<String, dynamic> map) {
    final text = map['text'] as String?;
    final mimeType = map['mimeType'] as String?;
    final localFilePath = map['localFilePath'] as String?;
    final uriRaw = map['uri'] as String?;
    return SharedContent(
      id: map['id'] as String?,
      text: text,
      subject: map['subject'] as String?,
      uri: uriRaw == null || uriRaw.isEmpty ? null : Uri.tryParse(uriRaw),
      mimeType: mimeType,
      localFilePath: localFilePath,
      copyError: map['copyError'] as String?,
      type: classify(
        text: text,
        mimeType: mimeType,
        localFilePath: localFilePath,
      ),
    );
  }

  static SharedContentType classify({
    String? text,
    String? mimeType,
    String? localFilePath,
  }) {
    final hasFile = localFilePath != null && localFilePath.isNotEmpty;
    final hasText = text != null && text.trim().isNotEmpty;
    final mime = mimeType?.toLowerCase() ?? '';
    final isVideo = mime.startsWith('video/');
    final isImage = mime.startsWith('image/');
    final looksLikeUrl = hasText && _looksLikeUrl(text.trim());

    if (hasFile && hasText) return SharedContentType.mixed;
    if (hasFile && isVideo) return SharedContentType.video;
    if (hasFile && isImage) return SharedContentType.image;
    if (hasFile) {
      final path = localFilePath.toLowerCase();
      if (path.endsWith('.mp4') ||
          path.endsWith('.webm') ||
          path.endsWith('.mov') ||
          path.endsWith('.mkv')) {
        return SharedContentType.video;
      }
      if (path.endsWith('.jpg') ||
          path.endsWith('.jpeg') ||
          path.endsWith('.png') ||
          path.endsWith('.webp') ||
          path.endsWith('.gif')) {
        return SharedContentType.image;
      }
    }
    if (looksLikeUrl) return SharedContentType.url;
    if (hasText) return SharedContentType.text;
    return SharedContentType.unknown;
  }

  static bool _looksLikeUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) {
      return true;
    }
    return RegExp(r'https?://', caseSensitive: false).hasMatch(value);
  }
}
