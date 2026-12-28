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
  runApp(const Bootstrap(open: _open));
}

Future<Deps> _open() async {
  final dir = await getApplicationSupportDirectory();
  final db = AppDatabase(
    openEncryptedDatabase(
      p.join(dir.path, 'kasvo.db'),
      await SecureKeyStore().getOrCreateKey(),
    ),
  );
  final ledger = Ledger(db);
  // Opens the file now, so a key or cipher problem stops start-up.
  await ledger.seedDefaults();
  final deps = Deps(ledger: ledger, device: AndroidDevice());
  await deps.load();
  await deps.device.setSecure(deps.secureScreen);
  return deps;
}
