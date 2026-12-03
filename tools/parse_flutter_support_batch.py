from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart

base = Path('/home/ubuntu/AurexSafe-integration/flutter/lib')
feature_dirs = [base / 'features' / name for name in ['chat', 'chatbot', 'complaints', 'notifications']]
files = [path for directory in feature_dirs for path in directory.rglob('*.dart')]
files += [base / 'aurexsafe_integration_example.dart', base / 'core' / 'constants' / 'app_constants.dart', base / 'core' / 'routes' / 'app_routes.dart', base / 'core' / 'network' / 'api_client.dart']
parser = Parser(Language(tree_sitter_dart.language()))
errors = []
for path in files:
    tree = parser.parse(path.read_bytes())
    if tree.root_node.has_error:
        errors.append(f'{path}: Dart syntax error')

for path in files:
    text = path.read_text(encoding='utf-8')
    for import_path in __import__('re').findall(r"import '([^']+)';", text):
        if import_path.startswith('../') or import_path.startswith('./'):
            if not (path.parent / import_path).resolve().exists():
                errors.append(f'{path}: missing local import {import_path}')

symbols = {
    base / 'core' / 'constants' / 'app_constants.dart': ['customerChatPath', 'customerChatbotPath', 'customerComplaintsPath', 'customerNotificationsPath', 'customerUploadsPath'],
    base / 'aurexsafe_integration_example.dart': ['ChatScreen', 'ChatbotScreen', 'ComplaintScreen', 'NotificationsScreen', 'AppRoutes.chat', 'AppRoutes.chatbot', 'AppRoutes.complaint', 'AppRoutes.notifications'],
    base / 'features' / 'chat' / 'services' / 'chat_service.dart': ['openThread', 'fetchThread', 'sendMessage', 'upload'],
    base / 'features' / 'chatbot' / 'services' / 'chatbot_service.dart': ['fetchHistory', 'send'],
    base / 'features' / 'complaints' / 'services' / 'complaint_service.dart': ['create', 'fetchMine', 'upload'],
    base / 'features' / 'notifications' / 'services' / 'notification_service.dart': ['fetchAll', 'markRead', 'markAllRead', 'deleteAll'],
}
for path, required in symbols.items():
    text = path.read_text(encoding='utf-8')
    for symbol in required:
        if symbol not in text:
            errors.append(f'{path}: missing {symbol}')

if errors:
    print('\n'.join(errors))
    raise SystemExit(1)
print(f'Flutter support batch audit passed for {len(files)} Dart files.')
