// Applique les réglages PyramidMail sur les dossiers générés par `flutter create`.
// Usage (à la racine du projet) : dart tool/patch_platforms.dart
import 'dart:io';

void edit(String path, String Function(String) f) {
  final file = File(path);
  if (!file.existsSync()) {
    stdout.writeln('· absent, ignoré : $path');
    return;
  }
  final before = file.readAsStringSync();
  final after = f(before);
  if (before == after) {
    stdout.writeln('= déjà à jour : $path');
  } else {
    file.writeAsStringSync(after);
    stdout.writeln('✓ modifié : $path');
  }
}

void main() {
  // Windows : titre de la fenêtre
  edit('windows/runner/main.cpp', (s) => s.replaceAll('L"pyramid_mail"', 'L"PyramidMail"'));

  // Android : nom + permission Internet (absente du manifeste de release par défaut)
  edit('android/app/src/main/AndroidManifest.xml', (s) {
    var o = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="PyramidMail"');
    if (!o.contains('android.permission.INTERNET')) {
      o = o.replaceFirst('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application');
    }
    return o;
  });

  // Android : minSdk 23 requis par flutter_secure_storage
  for (final p in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    edit(p, (s) => s.replaceAll(RegExp(r'minSdk(Version)?(\s*=\s*|\s+)flutter\.minSdkVersion'), 'minSdk = 23'));
  }

  // iOS : nom affiché + version minimale
  edit('ios/Runner/Info.plist', (s) => s.replaceAllMapped(
      RegExp(r'(<key>(?:CFBundleDisplayName|CFBundleName)</key>\s*<string>)[^<]*'),
      (m) => '${m[1]}PyramidMail'));
  edit('ios/Podfile', (s) => s.replaceFirst(RegExp(r"#?\s*platform :ios, '[^']*'"), "platform :ios, '13.0'"));

  // Le test généré par défaut référence MyApp, qui n'existe pas ici
  final t = File('test/widget_test.dart');
  if (t.existsSync()) {
    t.deleteSync();
    stdout.writeln('✓ supprimé : test/widget_test.dart');
  }
}
