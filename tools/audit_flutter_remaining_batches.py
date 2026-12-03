from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart
import re

root = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
feature_names = ['favorites', 'addresses', 'reviews', 'payment']
files = [p for name in feature_names for p in (root / 'features' / name).rglob('*.dart')]
files += [root / 'features' / 'orders' / 'models' / 'order_list_item_model.dart', root / 'features' / 'orders' / 'controllers' / 'my_orders_controller.dart', root / 'features' / 'orders' / 'screens' / 'my_orders_screen.dart', root / 'features' / 'services' / 'models' / 'service_request_list_item_model.dart', root / 'features' / 'services' / 'controllers' / 'my_service_requests_controller.dart', root / 'features' / 'services' / 'screens' / 'my_service_requests_screen.dart', root / 'core' / 'constants' / 'app_constants.dart', root / 'core' / 'routes' / 'app_routes.dart', root / 'aurexsafe_integration_example.dart']
parser = Parser(Language(tree_sitter_dart.language()))
errors = []
for path in files:
    tree = parser.parse(path.read_bytes())
    if tree.root_node.has_error: errors.append(f'{path}: Dart syntax error')
    text = path.read_text(encoding='utf-8')
    for import_path in re.findall(r"import '([^']+)';", text):
        if (import_path.startswith('../') or import_path.startswith('./')) and not (path.parent / import_path).resolve().exists(): errors.append(f'{path}: missing local import {import_path}')
required = {
    root / 'core' / 'constants' / 'app_constants.dart': ['customerFavoritesPath', 'customerAddressesPath', 'customerReviewsPath', 'customerPaymentsPath'],
    root / 'core' / 'routes' / 'app_routes.dart': ['favorites', 'myOrders', 'myServiceRequests', 'addresses', 'reviews', 'payment'],
    root / 'features' / 'favorites' / 'services' / 'favorite_service.dart': ['fetchAll', 'toggle', 'remove'],
    root / 'features' / 'addresses' / 'services' / 'address_service.dart': ['fetchAll', 'save', 'setDefault'],
    root / 'features' / 'reviews' / 'services' / 'review_service.dart': ['fetchFor', 'create', 'eligibility'],
    root / 'features' / 'payment' / 'services' / 'payment_service.dart': ['initiate', 'fetch'],
    root / 'aurexsafe_integration_example.dart': ['FavoritesScreen', 'MyOrdersScreen', 'AddressesScreen', 'ReviewsScreen', 'PaymentScreen'],
}
for path, symbols in required.items():
    text = path.read_text(encoding='utf-8')
    for symbol in symbols:
        if symbol not in text: errors.append(f'{path}: missing symbol {symbol}')
if errors:
    print('\n'.join(errors)); raise SystemExit(1)
print(f'Flutter remaining batches audit passed for {len(files)} Dart files.')
