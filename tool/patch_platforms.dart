import 'dart:io';

void updateFile(String path, String Function(String) update) {
  final file = File(path);
  if (!file.existsSync()) return;

  final original = file.readAsStringSync();
  final updated = update(original);
  if (updated != original) {
    file.writeAsStringSync(updated);
  }
}

void main() {
  updateFile('windows/runner/main.cpp', (source) {
    return source.replaceAll('L"pyramid_mail"', 'L"PyramidMail"');
  });

  updateFile('android/app/src/main/AndroidManifest.xml', (source) {
    var updated = source.replaceFirst(
      RegExp(r'android:label="[^"]*"'),
      'android:label="PyramidMail"',
    );

    if (!updated.contains('android.permission.INTERNET')) {
      updated = updated.replaceFirst(
        '<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
      );
    }
    return updated;
  });

  updateFile('android/app/build.gradle.kts', (source) {
    return source.replaceAll(
      RegExp(r'minSdk\\s*=\\s*flutter\\.minSdkVersion'),
      'minSdk = 23',
    );
  });

  updateFile('android/app/build.gradle', (source) {
    return source.replaceAll(
      RegExp(r'minSdkVersion\\s+flutter\\.minSdkVersion'),
      'minSdkVersion 23',
    );
  });

  updateFile('ios/Runner/Info.plist', (source) {
    return source.replaceAllMapped(
      RegExp(r'(<key>(?:CFBundleDisplayName|CFBundleName)</key>\\s*<string>)[^<]*'),
      (match) => '${match[1]}PyramidMail',
    );
  });

  updateFile('ios/Podfile', (source) {
    return source.replaceFirst(
      RegExp(r"^#?\\s*platform :ios, '[^']*'", multiLine: true),
      "platform :ios, '13.0'",
    );
  });

  updateFile('ios/Runner.xcodeproj/project.pbxproj', (source) {
    return source.replaceAll(
      RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;'),
      'IPHONEOS_DEPLOYMENT_TARGET = 13.0;',
    );
  });
}
