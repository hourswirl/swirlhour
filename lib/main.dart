import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'audio/haptics.dart';
import 'audio/sfx.dart';
import 'data/progress_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Baloo 2'], text);
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final store = await ProgressStore.load();
  Audio.instance
    ..soundOn = store.sound
    ..musicOn = store.music;
  Haptics.enabled = store.vibration;
  await Audio.instance.init();
  runApp(SwirlHourApp(store: store));
}
