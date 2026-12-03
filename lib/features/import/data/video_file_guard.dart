import 'dart:io';

import 'package:path/path.dart' as p;

class VideoFileCheck {
  const VideoFileCheck._({required this.isValid, this.message, this.bytes});

  final bool isValid;
  final String? message;
  final int? bytes;

  const VideoFileCheck.ok(int bytes)
      : this._(isValid: true, bytes: bytes);

  const VideoFileCheck.invalid(String message)
      : this._(isValid: false, message: message);
}

/// Vérifie qu'une vidéo locale est lisible avant prévisualisation ou envoi.
class VideoFileGuard {
  VideoFileGuard._();

  static const maxBytes = 100 * 1024 * 1024;

  static const allowedExtensions = {
    '.mp4',
    '.mov',
    '.webm',
    '.mkv',
    '.m4v',
    '.3gp',
  };

  static Future<VideoFileCheck> inspect(
    String path, {
    int maxBytes = VideoFileGuard.maxBytes,
  }) async {
    final file = File(path);
    if (!await file.exists()) {
      return const VideoFileCheck.invalid(
        'Le fichier vidéo est inaccessible.',
      );
    }

    final length = await file.length();
    if (length <= 0) {
      return const VideoFileCheck.invalid('Le fichier vidéo est vide.');
    }
    if (length > maxBytes) {
      return const VideoFileCheck.invalid(
        'La vidéo dépasse la taille maximale de 100 Mo.',
      );
    }

    final ext = p.extension(path).toLowerCase();
    if (ext.isNotEmpty && !allowedExtensions.contains(ext)) {
      return const VideoFileCheck.invalid(
        'Format vidéo non pris en charge.',
      );
    }
    if (ext.isEmpty && !await _looksLikeVideo(file)) {
      return const VideoFileCheck.invalid(
        'Format vidéo non pris en charge.',
      );
    }
    return VideoFileCheck.ok(length);
  }

  static Future<bool> _looksLikeVideo(File file) async {
    final raf = await file.open();
    try {
      final bytes = await raf.read(16);
      if (bytes.length >= 12) {
        final box = String.fromCharCodes(bytes.sublist(4, 8));
        if (box == 'ftyp') return true;
      }
      if (bytes.length >= 4 &&
          bytes[0] == 0x1A &&
          bytes[1] == 0x45 &&
          bytes[2] == 0xDF &&
          bytes[3] == 0xA3) {
        return true;
      }
      return false;
    } finally {
      await raf.close();
    }
  }
}
