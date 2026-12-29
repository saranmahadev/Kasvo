import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/bootstrap.dart';
import 'app/deps.dart';
import 'data/database.dart';
import 'data/key_store.dart';
import 'data/ledger.dart';
import 'data/secure_database.dart';
import 'platform/device.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Bootstrap(open: () => openKasvo(AndroidDevice())));
}

/// Opens the database on disk. End-to-end tests pass their own [device].
Future<Deps> openKasvo(Device device) async {
  final dir = await getApplicationSupportDirectory();
  final key = await SecureKeyStore().getOrCreateKey();
  final ledger = Ledger(
    AppDatabase(openEncryptedDatabase(p.join(dir.path, 'kasvo.db'), key)),
  );
  // Opens the file now, so a key or cipher problem stops start-up.
  await ledger.seedDefaults();
  final deps = Deps(
    ledger: ledger,
    device: device,
    deleteLeftovers: () async {
      await for (final file in dir.list()) {
        if (file is File && p.basename(file.path).startsWith('kasvo_')) {
          await file.delete();
        }
      }
    },
  );
  await deps.load();
  await deps.device.setSecure(deps.secureScreen);
  return deps;
}
