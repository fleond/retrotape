import 'audio_item.dart';

/// Normalizes text for fast, accent-insensitive multi-word search across
/// Spanish & English music libraries.
String normalizeSearchText(String input) {
  final lower = input.toLowerCase();
  final sb = StringBuffer();
  for (int i = 0; i < lower.length; i++) {
    final ch = lower[i];
    switch (ch) {
      case 'á':
      case 'à':
      case 'ä':
      case 'â':
        sb.write('a');
      case 'é':
      case 'è':
      case 'ë':
      case 'ê':
        sb.write('e');
      case 'í':
      case 'ì':
      case 'ï':
      case 'î':
        sb.write('i');
      case 'ó':
      case 'ò':
      case 'ö':
      case 'ô':
        sb.write('o');
      case 'ú':
      case 'ù':
      case 'ü':
      case 'û':
        sb.write('u');
      case 'ñ':
        sb.write('n');
      default:
        sb.write(ch);
    }
  }
  return sb.toString();
}

/// Multi-word accent-insensitive track matcher across title, artist, album,
/// folder name, and full file path.
bool trackMatchesQuery(AudioItem track, String rawQuery) {
  final normalizedQuery = normalizeSearchText(rawQuery.trim());
  if (normalizedQuery.isEmpty) return true;
  final tokens =
      normalizedQuery.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return true;

  final haystack = normalizeSearchText(
    '${track.title} ${track.artist} ${track.displayAlbum} ${track.folder} ${track.subtitle} ${track.uri}',
  );
  for (final tok in tokens) {
    if (!haystack.contains(tok)) return false;
  }
  return true;
}

/// Hierarchical directory node representing the user's on-disk music folders.
class FolderTreeNode {
  final String name;
  final List<String> pathSegments;
  final Map<String, FolderTreeNode> _children = {};
  final List<AudioItem> directTracks = [];

  FolderTreeNode({
    required this.name,
    required this.pathSegments,
  });

  List<FolderTreeNode> get subfolders {
    final list = _children.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// All tracks inside this folder and all nested subfolders in deterministic order.
  List<AudioItem> get allTracksRecursive {
    final out = <AudioItem>[...directTracks];
    for (final sub in subfolders) {
      out.addAll(sub.allTracksRecursive);
    }
    return out;
  }

  int get totalTrackCount {
    int count = directTracks.length;
    for (final sub in _children.values) {
      count += sub.totalTrackCount;
    }
    return count;
  }

  int get directSubfolderCount => _children.length;

  FolderTreeNode _child(String segment) {
    return _children.putIfAbsent(
      segment,
      () => FolderTreeNode(
        name: segment,
        pathSegments: [...pathSegments, segment],
      ),
    );
  }

  FolderTreeNode? findByPath(List<String> segments) {
    FolderTreeNode current = this;
    for (final seg in segments) {
      final next = current._children[seg];
      if (next == null) return null;
      current = next;
    }
    return current;
  }

  /// Builds a clean nested folder tree from [tracks] relative to [rootFolders].
  static FolderTreeNode build({
    required List<AudioItem> tracks,
    required List<String> rootFolders,
  }) {
    String cleanPath(String raw) {
      var p = raw.replaceAll('\\', '/').trim();
      while (p.endsWith('/') && p.length > 1) {
        p = p.substring(0, p.length - 1);
      }
      return p;
    }

    String shortRootLabel(String cleanRoot) {
      final parts = cleanRoot.split('/').where((s) => s.isNotEmpty).toList();
      if (parts.isEmpty) return cleanRoot;
      return parts.last;
    }

    final normalizedRoots = rootFolders
        .map(cleanPath)
        .where((r) => r.isNotEmpty)
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length)); // Longest prefix first

    final multiRoot = normalizedRoots.length > 1;
    final rootLabel = normalizedRoots.length == 1
        ? shortRootLabel(normalizedRoots.first)
        : 'Raíz';

    final root = FolderTreeNode(name: rootLabel, pathSegments: const []);

    for (final track in tracks) {
      if (track.isStream) continue;
      final cleanUri = cleanPath(track.uri);
      final slashIdx = cleanUri.lastIndexOf('/');
      final dirPath = slashIdx > 0 ? cleanUri.substring(0, slashIdx) : '';
      final dirLower = dirPath.toLowerCase();

      List<String> relSegments = const [];
      bool matchedRoot = false;

      for (final r in normalizedRoots) {
        final rLower = r.toLowerCase();
        if (dirLower == rLower) {
          relSegments = multiRoot ? [shortRootLabel(r)] : const [];
          matchedRoot = true;
          break;
        }
        if (dirLower.startsWith('$rLower/')) {
          final remainder = dirPath.substring(r.length + 1);
          final parts =
              remainder.split('/').where((s) => s.isNotEmpty).toList();
          relSegments = multiRoot ? [shortRootLabel(r), ...parts] : parts;
          matchedRoot = true;
          break;
        }
      }

      if (!matchedRoot) {
        if (dirPath.isNotEmpty) {
          final parts = dirPath.split('/').where((s) => s.isNotEmpty).toList();
          // Keep up to the last 3 meaningful segments so Android/Windows drive prefixes stay tidy
          relSegments = parts.length > 3
              ? parts.sublist(parts.length - 3)
              : parts;
        } else if (track.folder.isNotEmpty) {
          relSegments = [track.folder];
        }
      }

      var node = root;
      for (final seg in relSegments) {
        node = node._child(seg);
      }
      node.directTracks.add(track);
    }

    return root;
  }
}
