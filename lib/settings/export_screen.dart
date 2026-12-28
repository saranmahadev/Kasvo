import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/backup.dart';
import '../data/csv_transfer.dart';
import '../design/widgets.dart';
import '../domain/day.dart';

const _minPassphrase = 8;

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final _pass = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _lastBackup;

  Deps get deps => widget.deps;

  @override
  void initState() {
    super.initState();
    deps.ledger.setting('backup.last').then((d) {
      if (mounted) setState(() => _lastBackup = d);
    });
  }

  @override
  void dispose() {
    _pass.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save(
    String name,
    Uint8List bytes, {
    bool backup = false,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await deps.device.saveFile(name, bytes)) return;
    } catch (_) {
      return say(messenger, 'The file could not be saved');
    }
    if (backup) {
      await deps.ledger.setSetting('backup.last', deps.ledger.today);
      if (mounted) setState(() => _lastBackup = deps.ledger.today);
    }
    say(messenger, 'Saved $name');
  }

  Future<void> _csv() async => _save(
    'kasvo-${deps.ledger.today}.csv',
    utf8.encode(await exportCsv(deps.ledger, deps.currency)),
  );

  Future<void> _backup() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_pass.text.length < _minPassphrase) {
      return say(messenger, 'Use at least $_minPassphrase characters');
    }
    if (_pass.text != _again.text) {
      return say(messenger, 'The passphrases do not match');
    }
    setState(() => _busy = true);
    final bytes = await makeBackup(
      deps.ledger,
      _pass.text,
      rounds: deps.pinRounds * 5,
    );
    await _save('kasvo-${deps.ledger.today}.kasvo', bytes, backup: true);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _deleteAll() async {
    final navigator = Navigator.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'All accounts, expenses and settings are removed from this phone. '
          'Only a backup can bring them back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    navigator.popUntil((r) => r.isFirst);
    await deps.erase();
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Export and backup',
    children: [
      const SectionLabel('Spreadsheet'),
      const Text('A CSV of transactions. It is not encrypted.'),
      const SizedBox(height: 8),
      BigButton('Export CSV', quiet: true, onPressed: _csv),
      SectionLabel(
        'Encrypted backup',
        trailing: _lastBackup == null ? null : 'Last ${shortDay(_lastBackup!)}',
      ),
      const Text(
        'Everything, locked with a passphrase. Without the passphrase the file '
        'cannot be opened.',
      ),
      Field(
        key: const Key('passphrase'),
        label: 'Passphrase',
        controller: _pass,
        obscure: true,
      ),
      Field(
        key: const Key('passphrase-again'),
        label: 'Passphrase again',
        controller: _again,
        obscure: true,
      ),
      const SizedBox(height: 8),
      BigButton('Save backup', onPressed: _busy ? null : _backup),
      const SizedBox(height: 8),
      BigButton(
        'Restore a backup',
        quiet: true,
        onPressed: () => push(context, RestoreScreen(deps: deps)),
      ),
      const SizedBox(height: 32),
      TextButton(onPressed: _deleteAll, child: const Text('Delete everything')),
    ],
  );
}

class RestoreScreen extends StatefulWidget {
  const RestoreScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends State<RestoreScreen> {
  final _pass = TextEditingController();
  Uint8List? _file;
  bool _busy = false;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await widget.deps.device.openFile();
      if (file != null && mounted) setState(() => _file = file);
    } catch (_) {
      say(messenger, 'The file could not be read');
    }
  }

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final deps = widget.deps;
    setState(() => _busy = true);
    try {
      await restoreBackup(deps.ledger, _file!, _pass.text);
    } on BackupError catch (e) {
      if (mounted) setState(() => _busy = false);
      return say(messenger, e.message);
    }
    await deps.load();
    await deps.device.setSecure(deps.secureScreen);
    navigator.popUntil((r) => r.isFirst);
    await deps.ledger.setSetting('setup.done', 'yes');
    say(messenger, 'Backup restored');
  }

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Restore a backup',
    footer: _file == null
        ? BigButton('Choose a backup file', onPressed: _choose)
        : BigButton('Restore', onPressed: _busy ? null : _restore),
    children: [
      const Text('Restoring replaces what is in the app now.'),
      if (_file != null)
        Field(label: 'Passphrase', controller: _pass, obscure: true),
    ],
  );
}
