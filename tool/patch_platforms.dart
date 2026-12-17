import 'dart:io';

void updateFile(String path, String Function(String) update) {
  final file = File(path);
  if (!file.existsSync()) return;
  final original = file.readAsStringSync();
  final updated = update(original);
  if (updated != original) file.writeAsStringSync(updated);
}

void main() {
  updateFile('windows/runner/main.cpp', (source) {
    return source.replaceAll('L"pyramid_mail"', 'L"Mails"');
  });

  updateFile('android/app/src/main/AndroidManifest.xml', (source) {
    var updated = source.replaceFirst(
      RegExp(r'android:label="[^"]*"'),
      'android:label="Mails"',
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
    var updated = source.replaceAll(
      RegExp(r'namespace\s*=\s*"[^"]+"'),
      'namespace = "com.pyramid.mails"',
    );
    updated = updated.replaceAll(
      RegExp(r'applicationId\s*=\s*"[^"]+"'),
      'applicationId = "com.pyramid.mails"',
    );
    return updated.replaceAll(
      RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'),
      'minSdk = 23',
    );
  });

  updateFile('android/app/build.gradle', (source) {
    var updated = source.replaceAll(
      RegExp(r'namespace\s+"[^"]+"'),
      'namespace "com.pyramid.mails"',
    );
    updated = updated.replaceAll(
      RegExp(r'applicationId\s+"[^"]+"'),
      'applicationId "com.pyramid.mails"',
    );
    return updated.replaceAll(
      RegExp(r'minSdkVersion\s+flutter\.minSdkVersion'),
      'minSdkVersion 23',
    );
  });

  final kotlinRoot = Directory('android/app/src/main/kotlin');
  if (kotlinRoot.existsSync()) {
    for (final entity in kotlinRoot.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('MainActivity.kt')) continue;
      var source = entity.readAsStringSync();
      source = source.replaceFirst(
        RegExp(r'^package\s+[^;\r\n]+', multiLine: true),
        'package com.pyramid.mails',
      );
      final destination = File('android/app/src/main/kotlin/com/pyramid/mails/MainActivity.kt');
      destination.parent.createSync(recursive: true);
      destination.writeAsStringSync(source);
      if (entity.path != destination.path) entity.deleteSync();
      break;
    }
  }

  updateFile('ios/Runner/Info.plist', (source) {
    return source.replaceAllMapped(
      RegExp(r'(<key>(?:CFBundleDisplayName|CFBundleName)</key>\s*<string>)[^<]*'),
      (match) => match[1]! + 'Mails',
    );
  });

  updateFile('ios/Podfile', (source) {
    return source.replaceFirst(
      RegExp(r"^#?\s*platform :ios, '[^']*'", multiLine: true),
      "platform :ios, '13.0'",
    );
  });

  updateFile('ios/Runner.xcodeproj/project.pbxproj', (source) {
    var updated = source.replaceAll(
      RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;'),
      'PRODUCT_BUNDLE_IDENTIFIER = com.pyramid.mails;',
    );
    return updated.replaceAll(
      RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;'),
      'IPHONEOS_DEPLOYMENT_TARGET = 13.0;',
    );
  });
}
