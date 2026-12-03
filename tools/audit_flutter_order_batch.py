from __future__ import annotations

from pathlib import Path
import re

root = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
files = list((root / 'features' / 'orders').rglob('*.dart')) + [root / 'aurexsafe_integration_example.dart', root / 'core' / 'constants' / 'app_constants.dart', root / 'core' / 'routes' / 'app_routes.dart']
errors: list[str] = []

for path in files:
    text = path.read_text(encoding='utf-8')
    for opener, closer in [('(', ')'), ('[', ']'), ('{', '}')]:
        depth = 0
        quote = None
        escaped = False
        for char in text:
            if quote:
                if escaped:
                    escaped = False
                elif char == '\\':
                    escaped = True
                elif char == quote:
                    quote = None
                continue
            if char in ('"', "'"):
                quote = char
            elif char == opener:
                depth += 1
            elif char == closer:
                depth -= 1
                if depth < 0:
                    errors.append(f'{path}: unexpected {closer}')
                    break
        if depth != 0:
            errors.append(f'{path}: unbalanced {opener}{closer} depth={depth}')

for path in files:
    text = path.read_text(encoding='utf-8')
    for import_path in re.findall(r"import '([^']+)';", text):
        if import_path.startswith('../') or import_path.startswith('./'):
            resolved = (path.parent / import_path).resolve()
            if not resolved.exists():
                errors.append(f'{path}: missing local import {import_path}')

required = {
    root / 'core' / 'constants' / 'app_constants.dart': ['customerOrdersPath', 'customerProfilePath'],
    root / 'core' / 'routes' / 'app_routes.dart': ['checkout', 'orderTracking', 'complaint'],
    root / 'features' / 'orders' / 'services' / 'order_service.dart': ['fetchCheckoutData', 'createOrder', 'fetchOrder', 'fetchOrderStatus'],
    root / 'features' / 'orders' / 'screens' / 'checkout_screen.dart': ['CheckoutScreen', 'AppRoutes.payment'],
    root / 'features' / 'orders' / 'screens' / 'order_tracking_screen.dart': ['OrderTrackingScreen', 'AppRoutes.complaint'],
}
for path, symbols in required.items():
    text = path.read_text(encoding='utf-8')
    for symbol in symbols:
        if symbol not in text:
            errors.append(f'{path}: missing symbol {symbol}')

if errors:
    print('\n'.join(errors))
    raise SystemExit(1)

print(f'Audit passed for {len(files)} Dart files.')
