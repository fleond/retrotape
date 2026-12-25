import 'package:flutter/material.dart';
import '../models/cassette_skin.dart';

class AddRadioResult {
  final String name;
  final String url;
  final String genre;
  final String skinId;

  const AddRadioResult({
    required this.name,
    required this.url,
    required this.genre,
    required this.skinId,
  });
}

class AddRadioDialog extends StatefulWidget {
  final String initialSkinId;

  const AddRadioDialog({
    super.key,
    required this.initialSkinId,
  });

  @override
  State<AddRadioDialog> createState() => _AddRadioDialogState();
}

class _AddRadioDialogState extends State<AddRadioDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  late String _selectedSkinId;
  String _selectedGenre = 'Rock';

  static const _genres = ['Metal', 'Rock', 'Synth', 'Chill'];

  @override
  void initState() {
    super.initState();
    _selectedSkinId = widget.initialSkinId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AddRadioResult(
        name: _nameCtrl.text.trim(),
        url: _urlCtrl.text.trim(),
        genre: _selectedGenre,
        skinId: _selectedSkinId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1D24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF333846)),
      ),
      title: const Row(
        children: [
          Icon(Icons.radio_rounded, color: Color(0xFFF5B942)),
          SizedBox(width: 10),
          Text(
            'Agregar Emisora Online',
            style: TextStyle(
              color: Color(0xFFF2F4F8),
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration(
                  label: 'Nombre de la emisora',
                  hint: 'Ej. Metal FM 80s',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Escribe un nombre'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlCtrl,
                style: const TextStyle(color: Colors.white),
                keyboardType: TextInputType.url,
                decoration: _inputDecoration(
                  label: 'URL del stream (MP3 / AAC / Icecast / HLS)',
                  hint: 'https://ejemplo.com/stream.mp3',
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return 'Ingresa la URL del stream';
                  if (!text.startsWith('http://') &&
                      !text.startsWith('https://')) {
                    return 'Debe iniciar con http:// o https://';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Género',
                style: TextStyle(
                  color: Color(0xFF9EA6B8),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _genres.map((genre) {
                  final selected = genre == _selectedGenre;
                  return ChoiceChip(
                    label: Text(genre),
                    selected: selected,
                    selectedColor: genre == 'Metal'
                        ? const Color(0xFFE94B3C)
                        : const Color(0xFFF5B942),
                    backgroundColor: const Color(0xFF252A34),
                    labelStyle: TextStyle(
                      color: selected
                          ? const Color(0xFF141519)
                          : const Color(0xFFD0D6E2),
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                    onSelected: (_) => setState(() => _selectedGenre = genre),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'Diseño de cassette asignado',
                style: TextStyle(
                  color: Color(0xFF9EA6B8),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: CassetteSkin.presets.map((skin) {
                  final selected = skin.id == _selectedSkinId;
                  return ChoiceChip(
                    label: Text(skin.typeBadge),
                    selected: selected,
                    selectedColor: skin.labelAccent,
                    backgroundColor: const Color(0xFF252A34),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : const Color(0xFFD0D6E2),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedSkinId = skin.id),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancelar',
            style: TextStyle(color: Color(0xFF9EA6B8)),
          ),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFF5B942),
            foregroundColor: const Color(0xFF141519),
          ),
          onPressed: _submit,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text(
            'Guardar y reproducir',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Color(0xFF9EA6B8), fontSize: 13),
      hintStyle: const TextStyle(color: Color(0xFF5D6575), fontSize: 13),
      filled: true,
      fillColor: const Color(0xFF111318),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF2E3340)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF2E3340)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFF5B942)),
      ),
    );
  }
}
