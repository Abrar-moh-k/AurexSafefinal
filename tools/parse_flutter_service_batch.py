from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart

parser = Parser(Language(tree_sitter_dart.language()))
root = Path('/home/ubuntu/AurexSafe-integration/flutter/lib/features/services')
errors = []
for path in sorted(root.rglob('*.dart')):
    source = path.read_bytes()
    tree = parser.parse(source)
    if tree.root_node.has_error:
        errors.append(f'{path}: syntax errors')
        for node in tree.root_node.children:
            if node.has_error:
                errors.append(f'  {node.type} [{node.start_point} - {node.end_point}]')
if errors:
    print('\n'.join(errors))
    raise SystemExit(1)
print(f'Tree-sitter Dart parse passed for {len(list(root.rglob("*.dart")))} service files.')
