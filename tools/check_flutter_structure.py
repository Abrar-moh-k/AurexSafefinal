from pathlib import Path

errors = []
for root in (Path('flutter/Admin/lib'), Path('flutter/Delivery/lib')):
    for path in root.rglob('*.dart'):
        source = path.read_text(encoding='utf-8')
        counts = (source.count('{'), source.count('}'), source.count('('), source.count(')'), source.count('['), source.count(']'))
        if counts[0] != counts[1] or counts[2] != counts[3] or counts[4] != counts[5]:
            errors.append((str(path), counts))
if errors:
    raise SystemExit('\n'.join(map(str, errors)))
print('Admin/Delivery delimiter scan: PASS')
print('Dart files:', sum(1 for root in (Path('flutter/Admin/lib'), Path('flutter/Delivery/lib')) for _ in root.rglob('*.dart')))
