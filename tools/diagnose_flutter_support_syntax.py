from pathlib import Path
from tree_sitter import Language, Parser
import tree_sitter_dart

parser = Parser(Language(tree_sitter_dart.language()))
for path in [Path('/home/ubuntu/AurexSafe-integration/flutter/lib/features/chat/screens/chat_screen.dart'), Path('/home/ubuntu/AurexSafe-integration/flutter/lib/features/chatbot/screens/chatbot_screen.dart')]:
    tree = parser.parse(path.read_bytes())
    print(path)
    def walk(node):
        if node.has_error and (node.type == 'ERROR' or not node.children):
            print(node.type, node.start_point, node.end_point)
        for child in node.children:
            if child.has_error:
                walk(child)
    walk(tree.root_node)
