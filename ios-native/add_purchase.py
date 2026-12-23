# v1.3: Capacitor が作った Xcode プロジェクトに、アプリ内購入の Swift ファイルを足す
# (前は Ruby の xcodeproj を使っていたが、組み立ての途中で止まることがあったので、Python だけで行う)
import sys

PATH = 'ios/App/App.xcodeproj/project.pbxproj'
FILES = [('TenxStorePlugin.swift', '7E0A0001'), ('MainViewController.swift', '7E0A0002')]

with open(PATH, encoding='utf-8') as f:
    lines = f.read().split('\n')

if any('TenxStorePlugin.swift' in l for l in lines):
    print('purchase files already added')
    sys.exit(0)

out = []
counts = {'build': 0, 'ref': 0, 'group': 0, 'source': 0}
for line in lines:
    out.append(line)
    if 'AppDelegate.swift' not in line:
        continue
    # AppDelegate.swift が書いてある4か所それぞれのすぐ下に、同じ形で足す
    indent = line[:len(line) - len(line.lstrip())]
    if 'isa = PBXBuildFile' in line:
        kind, form = 'build', '{b} /* {n} in Sources */ = {{isa = PBXBuildFile; fileRef = {r} /* {n} */; }};'
    elif 'isa = PBXFileReference' in line:
        kind, form = 'ref', '{r} /* {n} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {n}; sourceTree = "<group>"; }};'
    elif 'in Sources */,' in line:
        kind, form = 'source', '{b} /* {n} in Sources */,'
    else:
        kind, form = 'group', '{r} /* {n} */,'
    counts[kind] += 1
    for name, code in FILES:
        out.append(indent + form.format(n=name, r=code + 'A' * 16, b=code + 'B' * 16))

if any(c != 1 for c in counts.values()):
    sys.exit('Xcode project has an unexpected shape: %s' % counts)

text = '\n'.join(out)
# AppTransaction(前に買った人の確認)は iOS 16 から使える
if 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;' not in text:
    sys.exit('IPHONEOS_DEPLOYMENT_TARGET = 15.0 was not found')
text = text.replace('IPHONEOS_DEPLOYMENT_TARGET = 15.0;', 'IPHONEOS_DEPLOYMENT_TARGET = 16.0;')
with open(PATH, 'w', encoding='utf-8') as f:
    f.write(text)
print('added purchase files')
