import '../feedback/cues.dart';

import 'dart:typed_data';

import '../feedback/cue_widgets.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/organise.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';

/// The optional parts of an expense.
class Details {
  const Details({
    this.tags = const {},
    this.place = '',
    this.receipt,
    this.template = false,
  });

  /// Tag ids.
  final Set<String> tags;
  final String place;
  final Uint8List? receipt;

  /// Whether to keep this entry as a template.
  final bool template;

  bool get isEmpty =>
      tags.isEmpty && place.isEmpty && receipt == null && !template;
}

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({super.key, required this.deps, required this.initial});

  final Deps deps;
  final Details initial;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late final _place = TextEditingController(text: widget.initial.place);
  final _tag = TextEditingController();
  late final _chosen = {...widget.initial.tags};
  late Uint8List? _receipt = widget.initial.receipt;
  late bool _template = widget.initial.template;
  List<TagRow> _tags = [];
  List<String> _places = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tags = await widget.deps.ledger.tags();
    final places = await widget.deps.ledger.places();
    if (mounted) {
      setState(() {
        _tags = tags;
        _places = places;
      });
    }
  }

  @override
  void dispose() {
    _place.dispose();
    _tag.dispose();
    super.dispose();
  }

  Future<void> _addTag() async {
    if (_tag.text.trim().isEmpty) return;
    final id = await widget.deps.ledger.addTag(_tag.text);
    _tag.clear();
    _chosen.add(id);
    await _load();
  }

  Future<void> _photo({required bool camera}) async {
    final bytes = await widget.deps.device.pickPhoto(camera: camera);
    if (bytes != null && mounted) setState(() => _receipt = bytes);
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: tr('Add details'),
    footer: BigButton(
      tr('Done'),
      key: const Key('done'),
      onPressed: () => Navigator.of(context).pop(
        Details(
          tags: _chosen,
          place: _place.text.trim(),
          receipt: _receipt,
          template: _template,
        ),
      ),
    ),
    children: [
      SectionLabel(tr('Tags')),
      Wrap(
        spacing: 8,
        children: [
          for (final t in _tags)
            FilterChip(
              label: Text(t.name),
              selected: _chosen.contains(t.id),
              onSelected: (on) {
                cues.play(Cue.tick);
                setState(() => on ? _chosen.add(t.id) : _chosen.remove(t.id));
              },
            ),
        ],
      ),
      Row(
        children: [
          Expanded(
            child: Field(
              key: const Key('new-tag'),
              label: tr('New tag'),
              controller: _tag,
            ),
          ),
          IconButton(
            key: const Key('add-tag'),
            tooltip: tr('Add tag'),
            onPressed: _addTag,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      Field(key: const Key('place'), label: tr('Place'), controller: _place),
      Wrap(
        spacing: 8,
        children: [
          for (final p in _places)
            ActionChip(
              label: Text(p),
              onPressed: () => setState(() => _place.text = p),
            ),
        ],
      ),
      SectionLabel(tr('Receipt')),
      if (_receipt != null) ...[
        ReceiptImage(_receipt!),
        TextButton(
          onPressed: () => setState(() => _receipt = null),
          child: Text(tr('Remove photo')),
        ),
      ],
      Row(
        children: [
          Expanded(
            child: BigButton(
              tr('Take photo'),
              quiet: true,
              onPressed: () => _photo(camera: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BigButton(
              tr('Choose photo'),
              quiet: true,
              onPressed: () => _photo(camera: false),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      CueSwitch(
        title: Text(tr('Save as a template')),
        subtitle: Text(tr('One tap next time')),
        value: _template,
        onChanged: (v) => setState(() => _template = v),
      ),
    ],
  );
}

class ReceiptImage extends StatelessWidget {
  const ReceiptImage(this.bytes, {super.key, this.height = 220});

  final Uint8List bytes;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: tr('Photo of the receipt'),
    child: Image.memory(
      bytes,
      height: height,
      fit: BoxFit.contain,
      // A damaged image shows its name instead of failing the screen.
      errorBuilder: (_, _, _) => Text(tr('This photo cannot be shown')),
    ),
  );
}
