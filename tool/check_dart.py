"""Static checks without the Flutter SDK: bracket balance (strings/comments stripped),
relative imports that exist, and package imports limited to declared dependencies."""
import os, re, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
pub = open(os.path.join(ROOT, 'pubspec.yaml'), encoding='utf-8').read()
deps = set(re.findall(r'^  ([a-z_]+):', pub, re.M)) | {'flutter', 'smart_portage', 'flutter_test', 'flutter_localizations'}
errors = []

def strip(src):
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            j = src.find('\n', i); i = n if j < 0 else j; continue
        if src.startswith('/*', i):
            j = src.find('*/', i + 2); i = n if j < 0 else j + 2; continue
        if c in '\'"':
            raw = i > 0 and src[i - 1] == 'r'
            triple = src.startswith(c * 3, i)
            q = c * 3 if triple else c
            j = i + len(q)
            depth_out = []
            while j < n:
                if not raw and src[j] == '\\':
                    j += 2; continue
                if not raw and src.startswith('${', j):
                    # interpolation: copy its brackets so they are balanced-checked too
                    k, d = j + 2, 1
                    while k < n and d:
                        if src[k] == '{': d += 1
                        elif src[k] == '}': d -= 1
                        k += 1
                    depth_out.append(strip(src[j + 2:k - 1]))
                    j = k; continue
                if src.startswith(q, j):
                    j += len(q); break
                if not triple and src[j] == '\n':
                    break
                j += 1
            out.append('""' + ''.join(depth_out)); i = j; continue
        out.append(c); i += 1
    return ''.join(out)

for dirpath, _, files in os.walk(os.path.join(ROOT, 'lib')):
    for name in files:
        if not name.endswith('.dart') or name.startswith('app_localizations'):
            continue
        path = os.path.join(dirpath, name)
        rel = os.path.relpath(path, ROOT)
        src = open(path, encoding='utf-8').read()
        code = strip(src)
        stack = []
        pairs = {')': '(', ']': '[', '}': '{'}
        line = 1
        for ch in code:
            if ch == '\n': line += 1
            if ch in '([{': stack.append((ch, line))
            elif ch in ')]}':
                if not stack or stack[-1][0] != pairs[ch]:
                    errors.append(f'{rel}:{line}: unbalanced {ch}'); break
                stack.pop()
        else:
            if stack: errors.append(f'{rel}:{stack[-1][1]}: unclosed {stack[-1][0]}')
        for imp in re.findall(r"^(?:import|export) '([^']+)'", src, re.M) + re.findall(r"if \(dart\.library\.\w+\) '([^']+)'", src):
            if imp.startswith('package:'):
                pkg = imp.split('/')[0][8:]
                if pkg not in deps: errors.append(f'{rel}: package not in pubspec: {pkg}')
                if pkg == 'smart_portage' and not os.path.exists(os.path.join(ROOT, 'lib', imp.split('/', 1)[1])) and 'l10n/app_localizations' not in imp:
                    errors.append(f'{rel}: missing {imp}')
            elif not imp.startswith('dart:'):
                target = os.path.normpath(os.path.join(dirpath, imp))
                if not os.path.exists(target) and not target.endswith('app_localizations.dart'):
                    errors.append(f'{rel}: missing import {imp}')
print('\n'.join(errors) if errors else 'dart checks OK')
sys.exit(1 if errors else 0)
