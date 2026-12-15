"""Check the language index, key combinations and local links without network access."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
readme = (root / 'README.md').read_text(encoding='utf-8')
anchors = re.findall(r'<a name="([\w-]+)"></a>', readme)
index = readme.split('## 阅读语言 · Languages', 1)[1].split('<a name=', 1)[0]
langs = re.findall(r'\]\(#([\w-]+)\)', index)
errors = []
if len(langs) != len(set(langs)) or len(anchors) != len(set(anchors)):
    errors.append('Duplicate language or anchor')
if set(langs) != set(anchors) - {'languages', 'build'} or not langs:
    errors.append('Mismatched language index and sections')
labels = {'zh-cn': '开始记录', 'zh-tw': '開始記錄', 'ja': '記録を開始'}
if '/releases/latest/download/Clipt-macOS-universal.zip' not in readme:
    errors.append('Missing the stable Universal 2 release link')
for lang in langs:
    marker = f'<a name="{lang}"></a>'
    body = readme.partition(marker)[2].split('<a name=', 1)[0]
    if not all(key in body for key in ('Ctrl + V', '⌘ + V', labels.get(lang, 'Start recording'))):
        errors.append(f'{lang}: check the shortcuts and first-run label')
for path in [root / 'README.md', *(root / 'docs').glob('*.md')]:
    for link in re.findall(r'\]\(([^)]+)\)', path.read_text(encoding='utf-8')):
        if link.startswith('https://'):
            continue
        if link.startswith('#'):
            if link[1:] not in anchors:
                errors.append(f'{path.name}: unknown anchor {link}')
        elif not (path.parent / link).is_file():
            errors.append(f'{path.name}: missing {link}')
if errors:
    raise SystemExit('\n'.join(errors))
print(f'OK: {len(langs)} language sections, key combinations, navigation and local files')
