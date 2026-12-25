import 'dart:io';
import '../models/audio_item.dart';

class LibraryScanResult {
  final List<AudioItem> tracks;
  final bool hadPermissionError;

  const LibraryScanResult({
    required this.tracks,
    required this.hadPermissionError,
  });
}

class LibraryScanner {
  static const Set<String> supportedExtensions = {
    'mp3',
    'flac',
    'wav',
    'ogg',
    'm4a',
    'aac',
    'opus',
    'wma',
  };

  /// Recursively scans [folders] for supported audio files.
  /// Handles unreadable subfolders gracefully without aborting the scan.
  Future<LibraryScanResult> scanFoldersRecursively(
    List<String> folders, {
    String? defaultSkinId,
    void Function(int foundCount)? onProgress,
  }) async {
    final tracks = <AudioItem>[];
    final seenPaths = <String>{};
    bool hadPermissionError = false;

    for (final folderPath in folders) {
      final dir = Directory(folderPath);
      if (!await dir.exists()) continue;

      try {
        final stream = dir.list(recursive: true, followLinks: false).handleError(
          (Object error) {
            if (error is FileSystemException) {
              hadPermissionError = true;
            }
          },
        );

        await for (final entity in stream) {
          if (entity is! File) continue;
          final path = entity.path;
          final ext = _extractExtension(path);
          if (!supportedExtensions.contains(ext)) continue;
          if (!seenPaths.add(path)) continue;

          tracks.add(
            parseAudioFilePath(
              path,
              preferredSkinId: defaultSkinId,
            ),
          );

          if (onProgress != null && tracks.length % 15 == 0) {
            onProgress(tracks.length);
          }
        }
      } on FileSystemException {
        hadPermissionError = true;
      } catch (_) {
        // Continue scanning remaining folders.
      }
    }

    // Sort naturally by folder path and title so albums stay grouped in order.
    tracks.sort((a, b) {
      final folderCmp = a.folder.toLowerCase().compareTo(b.folder.toLowerCase());
      if (folderCmp != 0) return folderCmp;
      return a.uri.toLowerCase().compareTo(b.uri.toLowerCase());
    });

    onProgress?.call(tracks.length);

    return LibraryScanResult(
      tracks: tracks,
      hadPermissionError: hadPermissionError,
    );
  }

  /// Parses an audio file path into a clean [AudioItem] with inferred title,
  /// artist, and parent folder/album name.
  static AudioItem parseAudioFilePath(
    String fullPath, {
    String? preferredSkinId,
  }) {
    final normalized = fullPath.replaceAll('\\', '/');
    final segments =
        normalized.split('/').where((s) => s.isNotEmpty).toList();
    final fileName = segments.isNotEmpty ? segments.last : fullPath;
    final parentFolder =
        segments.length >= 2 ? segments[segments.length - 2] : 'Música';
    final grandParent =
        segments.length >= 3 ? segments[segments.length - 3] : '';

    final ext = _extractExtension(fileName).toUpperCase();
    final dot = fileName.lastIndexOf('.');
    var rawBase = dot > 0 ? fileName.substring(0, dot) : fileName;
    rawBase = rawBase.replaceAll('_', ' ').trim();

    // Strip leading track numbers like "01 - ", "01. ", "1) "
    final cleaned = rawBase
        .replaceFirst(RegExp(r'^\d{1,3}\s*[-.)]\s*'), '')
        .trim();

    String artist = '';
    String title = cleaned.isEmpty ? rawBase : cleaned;

    // Infer "Artist - Title" if separated by " - "
    final dashIdx = title.indexOf(' - ');
    if (dashIdx > 0 && dashIdx < title.length - 3) {
      artist = title.substring(0, dashIdx).trim();
      title = title.substring(dashIdx + 3).trim();
    } else if (grandParent.isNotEmpty &&
        !_isGenericDir(grandParent) &&
        !_isGenericDir(parentFolder)) {
      artist = grandParent;
    }

    final subtitleParts = <String>[];
    if (artist.isNotEmpty) {
      subtitleParts.add(artist);
    }
    if (parentFolder.isNotEmpty && parentFolder != artist) {
      subtitleParts.add(parentFolder);
    }
    if (ext.isNotEmpty) {
      subtitleParts.add(ext);
    }

    return AudioItem(
      id: 'local_${normalized.hashCode.abs()}',
      title: title,
      subtitle: subtitleParts.join(' · '),
      uri: fullPath,
      isStream: false,
      preferredSkinId: preferredSkinId,
      artist: artist,
      folder: parentFolder,
      genre: 'Local',
    );
  }

  static bool _isGenericDir(String name) {
    final lower = name.toLowerCase();
    return const {
      '0',
      'emulated',
      'storage',
      'music',
      'musica',
      'música',
      'download',
      'downloads',
      'descargas',
      'audio',
      'users',
      'home',
    }.contains(lower);
  }

  static String _extractExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '';
    return path.substring(dot + 1).toLowerCase();
  }
}
