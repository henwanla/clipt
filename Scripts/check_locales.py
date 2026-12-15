"""Make missing UI labels and invalid format placeholders fail the build."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
code = '\n'.join(p.read_text() for p in (root/'Sources').glob('*.swift'))
required = set(re.findall(r'\bL\("([^"]+)"', code))
required.update(['全部','收藏','文本','链接','图片','文件'])
for lang in ['zh-Hans','zh-Hant','en','ja']:
    data = (root/'Resources'/f'{lang}.lproj'/'Localizable.strings').read_text()
    pairs = re.findall(r'^"([^"]+)" = "([^"]+)";$', data, re.M)
    labels = dict(pairs)
    if len(labels)!=len(pairs) or set(labels)!=required:
        raise SystemExit(f'{lang}: check duplicates or missing/unused keys: {set(labels)^required}')
    for key, value in pairs:
        if re.findall('%[a-zA-Z@%]',key)!=re.findall('%[a-zA-Z@%]',value):
            raise SystemExit(f'{lang}: invalid placeholders: {key}')
print(f'OK: 4 UI languages, {len(required)} labels each')
