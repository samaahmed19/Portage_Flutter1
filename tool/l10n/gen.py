"""Generates lib/l10n/app_en.arb + app_ar.arb from strings.py and checks the app:
- every key used in lib/ (l.key / context.l.key) exists;
- no key is unused (warning);
- both languages have every placeholder;
- keys do not clash with AppLocalizations members.
Exit code 1 on errors."""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
from strings import S, PLACEHOLDERS  # noqa: E402

RESERVED = {'localeName', 'delegate', 'localizationsDelegates', 'supportedLocales', 'of', 'code', 'hashCode', 'runtimeType', 'toString'}
errors = []

def placeholders(text):
    return re.findall(r'\{(\w+)\}', text)

for lang, idx in (('en', 0), ('ar', 1)):
    arb = {'@@locale': lang}
    for key, pair in S.items():
        if key in RESERVED:
            errors.append(f'key "{key}" clashes with an AppLocalizations member')
        text = pair[idx]
        arb[key] = text
        ph = placeholders(text)
        other = placeholders(pair[1 - idx])
        if sorted(ph) != sorted(other):
            errors.append(f'{key}: placeholders differ between en and ar')
        if lang == 'en' and ph:
            arb['@' + key] = {'placeholders': {p: {'type': PLACEHOLDERS.get(p, 'String')} for p in ph}}
    with open(os.path.join(ROOT, 'lib', 'l10n', f'app_{lang}.arb'), 'w', encoding='utf-8') as f:
        json.dump(arb, f, ensure_ascii=False, indent=2)
        f.write('\n')

used = set()
for dirpath, _, files in os.walk(os.path.join(ROOT, 'lib')):
    for name in files:
        if name.endswith('.dart') and not name.startswith('app_localizations'):
            src = open(os.path.join(dirpath, name), encoding='utf-8').read()
            used.update(re.findall(r'\bl\.([a-zA-Z_]\w*)', src))
missing = sorted(used - set(S))
unused = sorted(set(S) - used)
for k in missing:
    errors.append(f'used in lib/ but missing in strings.py: {k}')
if unused:
    print('unused keys (ok, but consider removing):', ', '.join(unused))
print(f'{len(S)} keys, {len(used)} used')
if errors:
    print('\n'.join('ERROR: ' + e for e in errors))
    sys.exit(1)
print('l10n OK')
