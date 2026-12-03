from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart
import re

base = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
files = []
for name in ['favorites', 'addresses', 'reviews', 'payment']:
    files += list((base / 'features' / name).rglob('*.dart'))
files += [base / 'features' / 'orders' / 'models' / 'order_list_item_model.dart', base / 'features' / 'orders' / 'controllers' / 'my_orders_controller.dart', base / 'features' / 'orders' / 'screens' / 'my_orders_screen.dart', base / 'features' / 'services' / 'models' / 'service_request_list_item_model.dart', base / 'features' / 'services' / 'controllers' / 'my_service_requests_controller.dart', base / 'features' / 'services' / 'screens' / 'my_service_requests_screen.dart', base / 'core' / 'constants' / 'app_constants.dart', base / 'core' / 'routes' / 'app_routes.dart', base / 'aurexsafe_integration_example.dart']
parser = Parser(Language(tree_sitter_dart.language()))
errors = []
for path in files:
    tree = parser.parse(path.read_bytes())
    if tree.root_node.has_error:
        error_nodes = []
        def walk(node):
            if node.type == 'ERROR' or (node.has_error and not node.children): error_nodes.append(f'{node.type}@{node.start_point}')
            for child in node.children: walk(child)
        walk(tree.root_node)
        errors.append(f'{path}: syntax errors {error_nodes[:8]}')
    text = path.read_text(encoding='utf-8')
    for import_path in re.findall(r"import '([^']+)';", text):
        if (import_path.startswith('../') or import_path.startswith('./')) and not (path.parent / import_path).resolve().exists():
            errors.append(f'{path}: missing import {import_path}')
if errors:
    print('\n'.join(errors))
    raise SystemExit(1)
print(f'Tree-sitter Dart parse passed for {len(files)} remaining-batch files.')
