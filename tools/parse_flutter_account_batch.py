from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart
import re

base = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
files = list((base / 'features' / 'account').rglob('*.dart')) + [base / 'features' / 'auth' / 'models' / 'auth_user.dart', base / 'core' / 'routes' / 'app_routes.dart', base / 'aurexsafe_integration_example.dart', base / 'core' / 'network' / 'api_client.dart']
parser = Parser(Language(tree_sitter_dart.language()))
errors = []
for path in files:
    tree = parser.parse(path.read_bytes())
    if tree.root_node.has_error:
        errors.append(f'{path}: Dart syntax error')
    for import_path in re.findall(r"import '([^']+)';", path.read_text(encoding='utf-8')):
        if import_path.startswith('../') or import_path.startswith('./'):
            if not (path.parent / import_path).resolve().exists(): errors.append(f'{path}: missing import {import_path}')
required = {
    base / 'core' / 'routes' / 'app_routes.dart': ['settings'],
    base / 'aurexsafe_integration_example.dart': ['ProfileScreen', 'SettingsScreen', 'AppRoutes.profile', 'AppRoutes.settings'],
    base / 'features' / 'account' / 'services' / 'account_service.dart': ['fetchProfile', 'updateProfile', 'updateSettings', 'changePassword', 'deleteAccount'],
    base / 'features' / 'account' / 'screens' / 'profile_screen.dart': ['ProfileScreen', 'AppRoutes.settings', 'AppRoutes.notifications'],
    base / 'features' / 'account' / 'screens' / 'settings_screen.dart': ['SettingsScreen', 'notificationOrders', 'changePassword', 'deleteAccount'],
}
for path, symbols in required.items():
    text = path.read_text(encoding='utf-8')
    for symbol in symbols:
        if symbol not in text: errors.append(f'{path}: missing {symbol}')
if errors:
    print('\n'.join(errors)); raise SystemExit(1)
print(f'Flutter account batch audit passed for {len(files)} Dart files.')
