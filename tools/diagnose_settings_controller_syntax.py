from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart
path = Path('/home/ubuntu/AurexSafe-integration/flutter/lib/features/account/controllers/settings_controller.dart')
tree = Parser(Language(tree_sitter_dart.language())).parse(path.read_bytes())
def walk(node):
    if node.has_error and (node.type == 'ERROR' or not node.children): print(node.type, node.start_point, node.end_point)
    for child in node.children:
        if child.has_error: walk(child)
walk(tree.root_node)
