import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/deps.dart';
import 'app/kasvo_app.dart';
import 'data/database.dart';
import 'data/key_store.dart';
import 'data/ledger.dart';
import 'data/secure_database.dart';
import 'platform/device.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  runApp(KasvoApp(deps: deps));
}
