import 'package:flutter/material.dart';
import '../models/lyrics_model.dart';
import '../screens/karaoke_screen.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';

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
  String _lastSyncedQuery = '';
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
    final query = widget.controller.effectiveLyricsSearchQuery;
    if (item != null &&
        (item.id != _lastSyncedTrackId || query != _lastSyncedQuery)) {
      _lastSyncedTrackId = item.id;
      _lastSyncedQuery = query;
      _lastActiveLine = -1;
      _searchCtrl.text = query;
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
    final target = (index * approxItemHeight - viewport * 0.35).clamp(
      0.0,
      _scrollCtrl.position.maxScrollExtent,
    );
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openManualEditor() async {
    final ctrl = widget.controller;
    final current = ctrl.currentLyrics;
    final initialText = current == null
        ? ''
        : (current.rawSyncedLyrics.isNotEmpty
            ? current.rawSyncedLyrics
            : current.plainLyrics);
    final textCtrl = TextEditingController(text: initialText);

    final savedText = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = RetroThemeColors.of(ctrl.isDarkMode);
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: c.surfaceBorder),
          ),
          title: Row(
            children: [
              Icon(Icons.edit_note_rounded, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Escribir o Pegar Letra',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admite texto normal o formato LRC sincronizado (ej: [00:15.20] Primera línea). Se guardará en RetroTape y como archivo .lrc/.txt junto a tu canción.',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textCtrl,
                  maxLines: 10,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                  ),
                  decoration: InputDecoration(
                    hintText: '[00:12.00] Pega aquí la letra...',
                    hintStyle: TextStyle(color: c.textMuted),
                    filled: true,
                    fillColor: c.surfaceInput,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: c.surfaceBorder),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancelar',
                style: TextStyle(color: c.textMuted),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.secondaryAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(textCtrl.text),
              icon: const Icon(Icons.save_rounded, size: 17),
              label: const Text(
                'Guardar letra',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );
    textCtrl.dispose();

    if (savedText != null && savedText.trim().isNotEmpty) {
      await ctrl.saveManualLyrics(savedText);
    }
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
        final c = RetroThemeColors.of(ctrl.isDarkMode);
        final lyrics = ctrl.currentLyrics;
        final results = ctrl.lyricsSearchResults;

        return Column(
          children: [
            // Search bar for synchronized lyrics (LRCLIB) + Manual editor
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 13),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (q) => ctrl.searchSyncedLyrics(q),
                      decoration: InputDecoration(
                        hintText: 'Buscar artista y canción...',
                        hintStyle: TextStyle(
                          color: c.textMuted,
                          fontSize: 12.5,
                        ),
                        prefixIcon: Icon(
                          Icons.lyrics_rounded,
                          size: 18,
                          color: c.accent,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: c.surfaceInput,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: c.surfaceBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: c.surfaceBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: c.accent),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF5B942),
                      foregroundColor: const Color(0xFF141519),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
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
                  if (ctrl.currentItem != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Escribir o pegar letra manualmente',
                      onPressed: _openManualEditor,
                      icon: Icon(
                        Icons.edit_note_rounded,
                        color: c.textSecondary,
                        size: 22,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
            ),

            // Toggle live synced lyrics on Lock Screen, Notification & Home Widget + Karaoke + Batch Auto-Fetch
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: ctrl.toggleLockScreenLyrics,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: ctrl.lockScreenLyrics
                                  ? c.accent.withValues(
                                      alpha: c.isDark ? 0.14 : 0.10)
                                  : c.surfaceInput,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ctrl.lockScreenLyrics
                                    ? c.accent.withValues(alpha: 0.55)
                                    : c.surfaceBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  ctrl.lockScreenLyrics
                                      ? Icons.lock_open_rounded
                                      : Icons.notifications_off_outlined,
                                  size: 15,
                                  color: ctrl.lockScreenLyrics
                                      ? c.accent
                                      : c.textMuted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Bloqueo / Widget',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  ctrl.lockScreenLyrics ? 'ON' : 'OFF',
                                  style: TextStyle(
                                    color: ctrl.lockScreenLyrics
                                        ? c.secondaryAccent
                                        : c.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              ctrl.translationMode != LyricsTranslationMode.off
                                  ? c.accent
                                  : c.textSecondary,
                          backgroundColor:
                              ctrl.translationMode != LyricsTranslationMode.off
                                  ? c.accent.withValues(alpha: 0.14)
                                  : null,
                          side: BorderSide(
                            color: ctrl.translationMode !=
                                    LyricsTranslationMode.off
                                ? c.accent
                                : c.surfaceBorder,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: ctrl.isTranslatingLyrics
                            ? null
                            : ctrl.cycleTranslationMode,
                        icon: ctrl.isTranslatingLyrics
                            ? SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.accent,
                                ),
                              )
                            : const Icon(Icons.translate_rounded, size: 15),
                        label: Text(
                          switch (ctrl.translationMode) {
                            LyricsTranslationMode.off => 'ES',
                            LyricsTranslationMode.bilingual => 'BI',
                            LyricsTranslationMode.spanishOnly => 'SOLO ES',
                          },
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.accent,
                          side: BorderSide(
                            color: c.accent.withValues(alpha: 0.65),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 7,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => KaraokeScreen(controller: ctrl),
                            ),
                          );
                        },
                        icon: const Icon(Icons.mic_external_on_rounded, size: 15),
                        label: const Text(
                          'Karaoke',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.secondaryAccent,
                          side: BorderSide(
                            color: c.secondaryAccent.withValues(alpha: 0.65),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: ctrl.isBatchFetchingLyrics
                            ? ctrl.cancelBatchFetchLyrics
                            : () => ctrl.batchFetchMissingLyrics(),
                        icon: Icon(
                          ctrl.isBatchFetchingLyrics
                              ? Icons.stop_rounded
                              : Icons.cloud_download_rounded,
                          size: 15,
                        ),
                        label: Text(
                          ctrl.isBatchFetchingLyrics ? 'Parar' : 'Lote',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (ctrl.isBatchFetchingLyrics) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceInput,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: c.secondaryAccent.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.secondaryAccent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Completando letras .LRC: ${ctrl.batchLyricsProcessed}/${ctrl.batchLyricsTotal} (${ctrl.batchLyricsSaved} guardadas)',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          LinearProgressIndicator(
                            value: ctrl.batchLyricsTotal > 0
                                ? (ctrl.batchLyricsProcessed /
                                        ctrl.batchLyricsTotal)
                                    .clamp(0.0, 1.0)
                                : null,
                            minHeight: 3.5,
                            color: c.secondaryAccent,
                            backgroundColor: c.surfaceBorder,
                          ),
                        ],
                      ),
                    ),
                  ],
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
                        'Resultados encontrados (${results.length}) — elige uno para ver y guardar:',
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
                            color: c.surfaceInput,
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
                                        ? c.secondaryAccent
                                            .withValues(alpha: 0.5)
                                        : c.surfaceBorder,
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
                                            ? c.secondaryAccent
                                                .withValues(alpha: 0.16)
                                            : c.accent.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.hasSynced ? 'SYNC' : 'TEXTO',
                                        style: TextStyle(
                                          color: item.hasSynced
                                              ? c.secondaryAccent
                                              : c.accent,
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
                                            style: TextStyle(
                                              color: c.textPrimary,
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
                                            style: TextStyle(
                                              color: c.textMuted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: c.textMuted,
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
                        Icon(
                          Icons.lyrics_outlined,
                          size: 44,
                          color: c.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Letras y Karaoke Sincronizado',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Busca letras sincronizadas en línea (LRCLIB), guárdalas permanentemente (.lrc/.txt + caché) o usa las letras embebidas en tus archivos.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (ctrl.currentItem != null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: c.accent,
                                  foregroundColor: c.isDark
                                      ? const Color(0xFF141519)
                                      : Colors.white,
                                ),
                                onPressed: () {
                                  final q = ctrl.effectiveLyricsSearchQuery;
                                  _searchCtrl.text = q;
                                  ctrl.searchSyncedLyrics(q);
                                },
                                icon: const Icon(Icons.auto_awesome_rounded,
                                    size: 16),
                                label: Text(
                                  'Buscar "${ctrl.effectiveLyricsSearchQuery}"',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: c.textPrimary,
                                  side: BorderSide(color: c.surfaceBorder),
                                ),
                                onPressed: _openManualEditor,
                                icon: const Icon(Icons.edit_note_rounded,
                                    size: 17),
                                label: const Text('Pegar / Editar'),
                              ),
                            ],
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
    final c = RetroThemeColors.of(ctrl.isDarkMode);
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
        // Metadata + Save action + Sync offset bar
        Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.surfaceInput,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: ctrl.currentLyricsSaved
                  ? c.secondaryAccent.withValues(alpha: 0.55)
                  : c.accent.withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lyrics.translatedTitle.isNotEmpty &&
                                  ctrl.translationMode !=
                                      LyricsTranslationMode.off &&
                                  lyrics.translatedTitle.toLowerCase() !=
                                      lyrics.trackName.toLowerCase()
                              ? '${lyrics.trackName} → ${lyrics.translatedTitle}'
                              : lyrics.trackName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          '${lyrics.artistName.isEmpty ? "Artista" : lyrics.artistName} · ${lyrics.hasSynced ? "SYNC (${lyrics.source})" : lyrics.source}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (ctrl.currentItem != null) ...[
                    if (!ctrl.currentLyricsSaved)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF28D17C),
                          foregroundColor: const Color(0xFF0C1410),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: ctrl.saveCurrentLyrics,
                        icon: const Icon(Icons.save_rounded, size: 15),
                        label: const Text(
                          'Guardar',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 11.5,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF143023),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                const Color(0xFF28D17C).withValues(alpha: 0.5),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 13,
                              color: Color(0xFF42F59B),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'GUARDADA',
                              style: TextStyle(
                                color: Color(0xFF42F59B),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  IconButton(
                    tooltip: 'Quitar letra',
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
              if (ctrl.lyricsSaveNote != null || (lyrics.hasSynced && !isStream))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      if (ctrl.lyricsSaveNote != null)
                        Expanded(
                          child: Text(
                            ctrl.lyricsSaveNote!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ctrl.currentLyricsSaved
                                  ? const Color(0xFF79E5AD)
                                  : const Color(0xFFF5D06B),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (lyrics.hasSynced && !isStream) ...[
                        const SizedBox(width: 6),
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
                    ],
                  ),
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
                      onTap: isStream ? null : () => ctrl.seek(line.timestamp),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? c.accent.withValues(alpha: c.isDark ? 0.16 : 0.12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: isCurrent
                              ? Border.all(
                                  color: c.accent.withValues(alpha: 0.65),
                                )
                              : null,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatTs(line.timestamp),
                              style: TextStyle(
                                color: isCurrent ? c.accent : c.textMuted,
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Builder(
                                builder: (_) {
                                  final es = lyrics.translatedLineAt(idx);
                                  final mode = ctrl.translationMode;
                                  final showEsOnly = mode ==
                                          LyricsTranslationMode.spanishOnly &&
                                      es != null;
                                  final showBilingual = mode ==
                                          LyricsTranslationMode.bilingual &&
                                      es != null &&
                                      es.toLowerCase() !=
                                          line.text.trim().toLowerCase();

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        showEsOnly ? es : line.text,
                                        style: TextStyle(
                                          color: isCurrent
                                              ? (c.isDark
                                                  ? const Color(0xFFFFE599)
                                                  : c.accent)
                                              : (isPast
                                                  ? c.textMuted
                                                  : c.textPrimary),
                                          fontSize: isCurrent ? 15.5 : 13.5,
                                          fontWeight: isCurrent
                                              ? FontWeight.w800
                                              : FontWeight.w500,
                                          height: 1.35,
                                        ),
                                      ),
                                      if (showBilingual)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 2),
                                          child: Text(
                                            es,
                                            style: TextStyle(
                                              color: isCurrent
                                                  ? c.secondaryAccent
                                                  : c.textSecondary,
                                              fontSize: isCurrent ? 13.0 : 11.5,
                                              fontWeight: isCurrent
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              fontStyle: FontStyle.italic,
                                              height: 1.3,
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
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
                    ctrl.translationMode != LyricsTranslationMode.off &&
                            lyrics.translatedPlainLyrics.trim().isNotEmpty
                        ? (ctrl.translationMode ==
                                LyricsTranslationMode.spanishOnly
                            ? lyrics.translatedPlainLyrics
                            : '${lyrics.translatedPlainLyrics}\n\n——— ORIGINAL ———\n\n${lyrics.plainLyrics}')
                        : lyrics.plainLyrics,
                    style: TextStyle(
                      color: c.textPrimary,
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
