import 'package:flutter/material.dart';
import '../models/lyrics_model.dart';
import '../services/audio_controller.dart';

class LyricsPanel extends StatefulWidget {
  final AudioController controller;

  const LyricsPanel({
    super.key,
    required this.controller,
  });

  @override
  State<LyricsPanel> createState() => _LyricsPanelState();
}

class _LyricsPanelState extends State<LyricsPanel> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  String? _lastSyncedTrackId;
  int _lastActiveLine = -1;

  @override
  void initState() {
    super.initState();
    _syncQueryFromTrack();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _syncQueryFromTrack() {
    final item = widget.controller.currentItem;
    if (item != null && item.id != _lastSyncedTrackId) {
      _lastSyncedTrackId = item.id;
      _lastActiveLine = -1;
      _searchCtrl.text = item.lyricsSearchQuery;
    }
  }

  void _onControllerChanged() {
    _syncQueryFromTrack();
    final lyrics = widget.controller.currentLyrics;
    if (lyrics == null || !lyrics.hasSynced) return;

    final activeIdx = lyrics.activeIndexAt(
      widget.controller.position,
      offset: Duration(milliseconds: widget.controller.lyricsOffsetMs),
    );
    if (activeIdx != _lastActiveLine && activeIdx >= 0) {
      _lastActiveLine = activeIdx;
      _scrollToLine(activeIdx);
    }
  }

  void _scrollToLine(int index) {
    if (!_scrollCtrl.hasClients) return;
    const approxItemHeight = 46.0;
    final viewport = _scrollCtrl.position.viewportDimension;
    final target =
        (index * approxItemHeight - viewport * 0.35).clamp(
      0.0,
      _scrollCtrl.position.maxScrollExtent,
    );
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  String _formatTs(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatSeconds(double? seconds) {
    if (seconds == null || seconds <= 0) return '';
    final total = seconds.round();
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final lyrics = ctrl.currentLyrics;
        final results = ctrl.lyricsSearchResults;

        return Column(
          children: [
            // Search bar for synchronized lyrics (LRCLIB)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (q) => ctrl.searchSyncedLyrics(q),
                      decoration: InputDecoration(
                        hintText: 'Buscar artista y canción...',
                        hintStyle: const TextStyle(
                          color: Color(0xFF6B7385),
                          fontSize: 12.5,
                        ),
                        prefixIcon: const Icon(
                          Icons.lyrics_rounded,
                          size: 18,
                          color: Color(0xFFF5B942),
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: const Color(0xFF101318),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFF2B303C)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFF2B303C)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFFF5B942)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF5B942),
                      foregroundColor: const Color(0xFF141519),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: ctrl.isLoadingLyrics
                        ? null
                        : () => ctrl.searchSyncedLyrics(_searchCtrl.text),
                    icon: const Icon(Icons.search_rounded, size: 17),
                    label: const Text(
                      'Sync',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (ctrl.isLoadingLyrics)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFFF5B942),
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Buscando letras sincronizadas en LRCLIB...',
                      style: TextStyle(
                        color: Color(0xFF9EA6B8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

            if (ctrl.lyricsError != null)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF241618),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFFF4D5A).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    ctrl.lyricsError!,
                    style: const TextStyle(
                      color: Color(0xFFFFB3B8),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),

            // Search Results Selector
            if (results.isNotEmpty)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                      child: Text(
                        'Resultados encontrados (${results.length}) — elige uno:',
                        style: const TextStyle(
                          color: Color(0xFF9EA6B8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final item = results[idx];
                          final durText = _formatSeconds(item.durationSeconds);
                          return Material(
                            color: const Color(0xFF101318),
                            borderRadius: BorderRadius.circular(11),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(11),
                              onTap: () => ctrl.selectLyricsResult(item),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: item.hasSynced
                                        ? const Color(0xFF28D17C)
                                            .withValues(alpha: 0.45)
                                        : const Color(0xFF2A2F3B),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: item.hasSynced
                                            ? const Color(0xFF143023)
                                            : const Color(0xFF2C2314),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.hasSynced ? 'SYNC' : 'TEXTO',
                                        style: TextStyle(
                                          color: item.hasSynced
                                              ? const Color(0xFF42F59B)
                                              : const Color(0xFFF5B942),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.trackName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFFF2F4F8),
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              if (item.artistName.isNotEmpty)
                                                item.artistName,
                                              if (item.albumName.isNotEmpty)
                                                item.albumName,
                                              if (durText.isNotEmpty) durText,
                                            ].join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF8C94A6),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: Color(0xFF6B7385),
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              )
            // Loaded Lyrics View
            else if (lyrics != null && !lyrics.isEmpty)
              Expanded(
                child: _buildLoadedLyrics(ctrl, lyrics),
              )
            // Empty prompt
            else if (!ctrl.isLoadingLyrics)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lyrics_outlined,
                          size: 44,
                          color: Color(0xFF434A59),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Letras y Karaoke Sincronizado',
                          style: TextStyle(
                            color: Color(0xFFEDF1F7),
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Lee archivos .lrc locales automáticamente o busca letras sincronizadas en línea (LRCLIB) para cualquier canción local o que escuches en la radio.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF8C94A6),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (ctrl.currentItem != null)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFF5B942),
                              side: const BorderSide(color: Color(0xFFF5B942)),
                            ),
                            onPressed: () {
                              final q = ctrl.currentItem!.lyricsSearchQuery;
                              _searchCtrl.text = q;
                              ctrl.searchSyncedLyrics(q);
                            },
                            icon: const Icon(Icons.auto_awesome_rounded,
                                size: 17),
                            label: Text(
                              'Buscar "${ctrl.currentItem!.title}"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildLoadedLyrics(AudioController ctrl, LyricsData lyrics) {
    final isStream = ctrl.currentItem?.isStream ?? false;
    final activeIdx = lyrics.hasSynced
        ? lyrics.activeIndexAt(
            ctrl.position,
            offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
          )
        : -1;
    final offsetSec = (ctrl.lyricsOffsetMs / 1000.0).toStringAsFixed(1);

    return Column(
      children: [
        // Metadata & Sync offset bar
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF101318),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF282E3B)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lyrics.trackName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFF5B942),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                    Text(
                      '${lyrics.artistName.isEmpty ? "Artista" : lyrics.artistName} · ${lyrics.hasSynced ? "SYNC (${lyrics.source})" : lyrics.source}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8C94A6),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (lyrics.hasSynced && !isStream) ...[
                _MiniSyncBtn(
                  label: '-0.5s',
                  onTap: () => ctrl.adjustLyricsOffset(-500),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: ctrl.resetLyricsOffset,
                  child: Text(
                    '${ctrl.lyricsOffsetMs >= 0 ? "+" : ""}${offsetSec}s',
                    style: const TextStyle(
                      color: Color(0xFF42F59B),
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _MiniSyncBtn(
                  label: '+0.5s',
                  onTap: () => ctrl.adjustLyricsOffset(500),
                ),
              ],
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Quitar letra guardada',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: Color(0xFF8C94A6),
                ),
                onPressed: ctrl.clearCurrentLyrics,
              ),
            ],
          ),
        ),

        // Synced LRC interactive lines OR Plain text
        Expanded(
          child: lyrics.hasSynced
              ? ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 48),
                  itemCount: lyrics.syncedLines.length,
                  itemBuilder: (context, idx) {
                    final line = lyrics.syncedLines[idx];
                    final isCurrent = idx == activeIdx;
                    final isPast = activeIdx >= 0 && idx < activeIdx;

                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: isStream
                          ? null
                          : () => ctrl.seek(line.timestamp),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? const Color(0xFF282112)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: isCurrent
                              ? Border.all(
                                  color: const Color(0xFFF5B942)
                                      .withValues(alpha: 0.65),
                                )
                              : null,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTs(line.timestamp),
                              style: TextStyle(
                                color: isCurrent
                                    ? const Color(0xFFF5B942)
                                    : const Color(0xFF565E70),
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                line.text,
                                style: TextStyle(
                                  color: isCurrent
                                      ? const Color(0xFFFFE599)
                                      : (isPast
                                          ? const Color(0xFF7B8394)
                                          : const Color(0xFFD0D6E2)),
                                  fontSize: isCurrent ? 15.5 : 13.5,
                                  fontWeight: isCurrent
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                  child: SelectableText(
                    lyrics.plainLyrics,
                    style: const TextStyle(
                      color: Color(0xFFE2E7F0),
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _MiniSyncBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _MiniSyncBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF1D222C),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF343B4C)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFFD0D6E2),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
