from __future__ import annotations

import shutil
from pathlib import Path

SOURCE = Path('/home/ubuntu/AurexSafe-integration/flutter')
DEST = Path('/home/ubuntu/AurexSafe-Flutter')

APP_CONFIG = {
    'Customer': {
        'package': 'aurexsafe_customer',
        'entrypoint': 'main.dart',
        'features': [
            'account', 'addresses', 'auth', 'cart', 'categories', 'chat', 'chatbot',
            'complaints', 'favorites', 'home', 'notifications', 'orders', 'payment',
            'product_details', 'reviews', 'search', 'services',
        ],
        'run': 'flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api',
        'description': 'تطبيق العميل للتصفح والشراء والطلبات والخدمات والدعم.',
    },
    'Vendor': {
        'package': 'aurexsafe_vendor',
        'entrypoint': 'vendor_main.dart',
        'features': [
            'vendor_account', 'vendor_auth', 'vendor_catalog', 'vendor_chatbot',
            'vendor_communication', 'vendor_operations', 'vendor_reports',
        ],
        'run': 'flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api',
        'description': 'تطبيق التاجر لإدارة المنتجات والخدمات والطلبات والتقارير والمحفظة.',
    },
    'Admin': {
        'package': 'aurexsafe_admin',
        'entrypoint': 'admin_main.dart',
        'features': [
            'admin_auth', 'admin_catalog', 'admin_content', 'admin_dashboard',
            'admin_finance', 'admin_management', 'admin_orders', 'admin_shell',
            'admin_support', 'admin_system',
        ],
        'run': 'flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api',
        'description': 'لوحة إدارة Flutter Web لإدارة المنصة والصلاحيات والمالية والمحتوى.',
    },
}


def copy_tree(src: Path, dst: Path) -> None:
    if src.exists():
        shutil.copytree(src, dst, dirs_exist_ok=True)


def make_pubspec(src: Path, dst: Path, package: str, description: str) -> None:
    text = src.read_text(encoding='utf-8')
    lines = text.splitlines()
    if lines and lines[0].startswith('name:'):
        lines[0] = f'name: {package}'
    if len(lines) > 1 and lines[1].startswith('description:'):
        lines[1] = f'description: {description}'
    dst.write_text('\n'.join(lines) + '\n', encoding='utf-8')


def app_readme(name: str, config: dict) -> str:
    return f'''# AurexSafe {name} Flutter App

هذا مشروع Flutter مستقل خاص بـ **{name}**. يتصل بنفس Laravel Backend المشترك، لكنه يملك `pubspec.yaml` و`lib/` و`assets/` وملفات إعداد مستقلة عن التطبيقين الآخرين.

## التشغيل

```bash
flutter pub get
{config['run']}
```

عنوان Laravel المحلي للـChrome وiOS Simulator هو `http://127.0.0.1:8000/api`. داخل Android Emulator استخدم `http://10.0.2.2:8000/api`. لا تستخدم HTTP عند بناء Release؛ استخدم HTTPS.

## التحقق

```bash
flutter analyze
flutter test
```

## Backend المشترك

شغّل Laravel من `../AurexSafe-integration/backend` على المنفذ 8000، وشغّل Python AI من `../AurexSafe-integration/python/chatbot_ai` على المنفذ 8010 عند الحاجة. لا يتصل هذا التطبيق بقاعدة البيانات مباشرة.

## نطاق التطبيق

{config['description']}
'''


def main() -> None:
    if not SOURCE.exists():
        raise SystemExit(f'Source Flutter project not found: {SOURCE}')
    if DEST.exists():
        shutil.rmtree(DEST)
    DEST.mkdir(parents=True)

    root_readme = '''# AurexSafe-Flutter

مجلد يحتوي على ثلاثة مشاريع Flutter مستقلة مرتبطة بـAurexSafe Laravel Backend المشترك:

```text
AurexSafe-Flutter/
├── Customer/   تطبيق العميل، entrypoint: lib/main.dart
├── Vendor/     تطبيق التاجر، entrypoint: lib/vendor_main.dart
└── Admin/      لوحة الإدارة، entrypoint: lib/admin_main.dart
```

كل مجلد من المجلدات الثلاثة مشروع Flutter مستقل ويمكن فتحه وتشغيله منفردًا في Visual Studio Code. تم نسخ Core وAssets والتبعيات داخل كل مشروع حتى لا يعتمد أي تطبيق على مسار Flutter شقيق وقت التشغيل.

## Backend المشترك

يبقى Laravel في `../AurexSafe-integration/backend`، وتبقى خدمة Python AI في `../AurexSafe-integration/python/chatbot_ai`. شغّل Laravel على 8000 وPython على 8010، ثم شغّل التطبيق المطلوب من مجلده.

## التشغيل السريع

```bash
cd Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للوحة الإدارة:

```bash
cd Admin
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```
'''
    (DEST / 'README_AR.md').write_text(root_readme, encoding='utf-8')
    (DEST / '.gitignore').write_text('''.dart_tool/\nbuild/\n.flutter-plugins\n.flutter-plugins-dependencies\n.packages\n.pub-cache/\n''', encoding='utf-8')

    common_files = ['analysis_options.yaml', '.gitignore']
    common_dirs = ['assets', 'lib/core', 'lib/models']
    for name, config in APP_CONFIG.items():
        app_dir = DEST / name
        (app_dir / 'lib').mkdir(parents=True)
        for file_name in common_files:
            source_file = SOURCE / file_name
            if source_file.exists():
                shutil.copy2(source_file, app_dir / file_name)
        for directory in common_dirs:
            copy_tree(SOURCE / directory, app_dir / directory)
        for feature in config['features']:
            copy_tree(SOURCE / 'lib/features' / feature, app_dir / 'lib/features' / feature)
        if name in ('Vendor', 'Admin'):
            copy_tree(SOURCE / 'lib/features/auth/models', app_dir / 'lib/features/auth/models')
        shutil.copy2(SOURCE / 'lib' / config['entrypoint'], app_dir / 'lib' / config['entrypoint'])
        make_pubspec(SOURCE / 'pubspec.yaml', app_dir / 'pubspec.yaml', config['package'], config['description'])
        (app_dir / 'README_AR.md').write_text(app_readme(name, config), encoding='utf-8')
        (app_dir / '.vscode').mkdir(exist_ok=True)
        (app_dir / '.vscode' / 'settings.json').write_text('''{\n  "dart.lineLength": 120,\n  "editor.formatOnSave": true\n}\n''', encoding='utf-8')

    print(f'Created independent Flutter projects under {DEST}')
    for name, config in APP_CONFIG.items():
        files = list((DEST / name).rglob('*'))
        print(f'{name}: {len([p for p in files if p.is_file()])} files, {len(config["features"])} feature groups')


if __name__ == '__main__':
    main()
