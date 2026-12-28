import 'package:flutter/material.dart';
import '../services/audio_controller.dart';
import '../services/radio_browser_service.dart';
import '../theme/retro_theme.dart';

/// Global 30,000+ free internet radio browser powered by Radio-Browser API.
class RadioBrowserSheet extends StatefulWidget {
  final AudioController controller;

  const RadioBrowserSheet({
    super.key,
    required this.controller,
  });

  @override
  State<RadioBrowserSheet> createState() => _RadioBrowserSheetState();
}

class _RadioBrowserSheetState extends State<RadioBrowserSheet> {
  final RadioBrowserService _service = RadioBrowserService();
  final TextEditingController _queryCtrl = TextEditingController();
  String _selectedTag = 'rock';
  bool _loading = false;
  String? _error;
  List<RadioBrowserStation> _results = [];

  @override
  void initState() {
    super.initState();
    _runSearch(tag: _selectedTag);
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch({String? query, String? tag}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _service.searchStations(
        query: query ?? _queryCtrl.text,
        tag: (query != null && query.trim().isNotEmpty)
            ? ''
            : (tag ?? _selectedTag),
      );
      if (mounted) {
        setState(() {
          _results = list;
          if (list.isEmpty) {
            _error = 'No se encontraron emisoras para esa búsqueda.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final c = RetroThemeColors.of(ctrl.isDarkMode);

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: c.surfaceBorder, width: 1.4),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: c.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.public_rounded, color: c.accent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EXPLORADOR MUNDIAL DE RADIOS',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Text(
                          'Radio-Browser API · +30,000 emisoras gratis con ICY en vivo',
                          style: TextStyle(color: c.textMuted, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: c.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 13),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (q) => _runSearch(query: q),
                      decoration: InputDecoration(
                        hintText: 'Buscar por nombre o género (ej: Metallica, Colombia)...',
                        hintStyle: TextStyle(color: c.textMuted, fontSize: 12),
                        prefixIcon:
                            Icon(Icons.search_rounded, size: 18, color: c.accent),
                        isDense: true,
                        filled: true,
                        fillColor: c.surfaceInput,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: c.surfaceBorder),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor:
                          c.isDark ? const Color(0xFF141519) : Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                    onPressed:
                        _loading ? null : () => _runSearch(query: _queryCtrl.text),
                    child: const Text(
                      'Buscar',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

            // Quick genre tag pills
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: RadioBrowserService.quickTags.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final tag = RadioBrowserService.quickTags[idx];
                  final selected = _selectedTag == tag && _queryCtrl.text.isEmpty;
                  return GestureDetector(
                    onTap: () {
                      _queryCtrl.clear();
                      setState(() => _selectedTag = tag);
                      _runSearch(query: '', tag: tag);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? c.accent.withValues(alpha: 0.2)
                            : c.surfaceInput,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? c.accent : c.surfaceBorder,
                        ),
                      ),
                      child: Text(
                        tag.toUpperCase(),
                        style: TextStyle(
                          color: selected ? c.accent : c.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: c.accent),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: c.textMuted, fontSize: 12.5),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                          itemCount: _results.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final st = _results[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: c.surfaceInput,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: c.surfaceBorder),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Escuchar ahora',
                                    icon: Icon(
                                      Icons.play_circle_fill_rounded,
                                      color: c.accent,
                                      size: 28,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        ctrl.previewRadioBrowserStation(st),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          st.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          st.subtitle,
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
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: c.secondaryAccent,
                                      side: BorderSide(
                                        color: c.secondaryAccent
                                            .withValues(alpha: 0.65),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () async {
                                      await ctrl.saveRadioBrowserStation(st);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Emisora "${st.name}" guardada',
                                            ),
                                            duration:
                                                const Duration(seconds: 2),
                                          ),
                                        );
                                      }
                                    },
                                    icon: const Icon(Icons.add_rounded, size: 15),
                                    label: const Text(
                                      'Guardar',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
