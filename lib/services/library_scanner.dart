import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import '../models/audio_item.dart';

class LibraryScanResult {
  final List<AudioItem> tracks;
  final bool hadPermissionError;
  final int skippedShortCount;

  const LibraryScanResult({
    required this.tracks,
    required this.hadPermissionError,
    this.skippedShortCount = 0,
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

  /// Recursively scans [folders] for supported audio files, extracting real
  /// ID3/FLAC/MP4 tags, durations, track numbers, and cached album cover art.
  /// Handles unreadable subfolders or exotic files gracefully without aborting.
  Future<LibraryScanResult> scanFoldersRecursively(
    List<String> folders, {
    String? defaultSkinId,
    bool ignoreShortAudio = true,
    int minDurationSeconds = 15,
    void Function(int foundCount)? onProgress,
  }) async {
    final tracks = <AudioItem>[];
    final seenPaths = <String>{};
    final albumCoverCache = <String, String>{};
    bool hadPermissionError = false;
    int skippedShortCount = 0;

    final coverDir = await _ensureCoverCacheDir();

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

          final item = await readAudioItemWithMetadata(
            path,
            preferredSkinId: defaultSkinId,
            coverDir: coverDir,
            albumCoverCache: albumCoverCache,
          );

          if (ignoreShortAudio &&
              item.durationMs != null &&
              item.durationMs! > 0 &&
              item.durationMs! < minDurationSeconds * 1000) {
            skippedShortCount++;
            continue;
          }

          tracks.add(item);

          if (onProgress != null && tracks.length % 12 == 0) {
            onProgress(tracks.length);
          }
        }
      } on FileSystemException {
        hadPermissionError = true;
      } catch (_) {
        // Continue scanning remaining folders.
      }
    }

    // Sort naturally by album/folder, then authentic ID3/FLAC track number, then path.
    tracks.sort((a, b) {
      final albumCmp = a.displayAlbum
          .toLowerCase()
          .compareTo(b.displayAlbum.toLowerCase());
      if (albumCmp != 0) return albumCmp;
      if (a.trackNumber != null && b.trackNumber != null) {
        final trkCmp = a.trackNumber!.compareTo(b.trackNumber!);
        if (trkCmp != 0) return trkCmp;
      } else if (a.trackNumber != null) {
        return -1;
      } else if (b.trackNumber != null) {
        return 1;
      }
      return a.uri.toLowerCase().compareTo(b.uri.toLowerCase());
    });

    onProgress?.call(tracks.length);

    return LibraryScanResult(
      tracks: tracks,
      hadPermissionError: hadPermissionError,
      skippedShortCount: skippedShortCount,
    );
  }

  /// Reads real ID3/Vorbis/MP4 metadata and embedded cover art from [fullPath],
  /// gracefully falling back to clean filename parsing if tags are missing.
  static Future<AudioItem> readAudioItemWithMetadata(
    String fullPath, {
    String? preferredSkinId,
    Directory? coverDir,
    Map<String, String>? albumCoverCache,
  }) async {
    final fallback = parseAudioFilePath(
      fullPath,
      preferredSkinId: preferredSkinId,
    );

    try {
      final file = File(fullPath);
      if (!await file.exists()) return fallback;

      // Fast pass: check if we already cached cover art for this folder so we
      // can skip heavy image byte parsing when unnecessary.
      final folderKey = fallback.folder.toLowerCase();
      final cachedByFolder = albumCoverCache?[folderKey];
      final meta = readMetadata(file, getImage: cachedByFolder == null);

      final realTitle = (meta.title ?? '').trim();
      final realArtist = (meta.artist ?? '').trim();
      final realAlbum = (meta.album ?? '').trim();
      final realGenre =
          meta.genres.isNotEmpty ? meta.genres.first.trim() : '';
      final durationMs = meta.duration?.inMilliseconds;
      final trackNum =
          (meta.trackNumber != null && meta.trackNumber! > 0)
              ? meta.trackNumber
              : null;
      final year = meta.year?.year;

      final title = realTitle.isNotEmpty ? realTitle : fallback.title;
      final artist = realArtist.isNotEmpty ? realArtist : fallback.artist;
      final album = realAlbum.isNotEmpty ? realAlbum : fallback.folder;
      final genre = realGenre.isNotEmpty ? realGenre : fallback.genre;

      String? coverArtPath = cachedByFolder;
      if (coverArtPath == null && meta.pictures.isNotEmpty) {
        final targetDir = coverDir ?? await _ensureCoverCacheDir();
        if (targetDir != null) {
          final pic = meta.pictures.first;
          if (pic.bytes.isNotEmpty && pic.bytes.length <= 4 * 1024 * 1024) {
            final cacheKey =
                '${artist.toLowerCase()}|${album.toLowerCase()}|${fallback.folder.toLowerCase()}';
            final isPng = pic.bytes.length >= 4 &&
                pic.bytes[0] == 0x89 &&
                pic.bytes[1] == 0x50;
            final ext = isPng ? 'png' : 'jpg';
            final outFile = File(
              '${targetDir.path}${Platform.pathSeparator}cov_${cacheKey.hashCode.abs()}.$ext',
            );
            if (!await outFile.exists()) {
              await outFile.writeAsBytes(pic.bytes, flush: false);
            }
            coverArtPath = outFile.path;
            albumCoverCache?[folderKey] = coverArtPath;
          }
        }
      }

      final ext = _extractExtension(fullPath).toUpperCase();
      final subtitleParts = <String>[];
      if (artist.isNotEmpty) subtitleParts.add(artist);
      if (album.isNotEmpty && album != artist) subtitleParts.add(album);
      if (year != null && year >= 1900 && year <= 2100) {
        subtitleParts.add('$year');
      } else if (ext.isNotEmpty) {
        subtitleParts.add(ext);
      }

      return fallback.copyWith(
        title: title,
        subtitle: subtitleParts.join(' · '),
        artist: artist,
        album: album,
        genre: genre,
        trackNumber: trackNum,
        year: year,
        durationMs: (durationMs != null && durationMs > 0) ? durationMs : null,
        coverArtPath: coverArtPath,
      );
    } catch (_) {
      return fallback;
    }
  }

  static Future<Directory?> _ensureCoverCacheDir() async {
    try {
      final dir = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}retrotape_covers',
      );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      return null;
    }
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

    // Extract optional leading track number like "01 - ", "01. ", "1) "
    final trkMatch = RegExp(r'^(\d{1,3})\s*[-.)]\s*').firstMatch(rawBase);
    final parsedTrackNum =
        trkMatch != null ? int.tryParse(trkMatch.group(1) ?? '') : null;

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
      album: parentFolder,
      folder: parentFolder,
      genre: 'Local',
      trackNumber: parsedTrackNum,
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
