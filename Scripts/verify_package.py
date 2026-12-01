#!/usr/bin/env python3
"""Portable artifact verification; this is not a Swift compiler or a tvOS runtime test."""
from pathlib import Path
import json, plistlib, re, xml.etree.ElementTree as ET
root = Path(__file__).resolve().parents[1]
for name in ['Info.plist','PrivacyInfo.xcprivacy']:
 with (root/'Resources'/name).open('rb') as f: plistlib.load(f)
 print('PASS: valid',name)
project = (root/'VideoAtNAS.xcodeproj'/'project.pbxproj').read_text()
ids = set(re.findall(r'\b([A-F0-9]{24})\s*=\s*\{\s*isa\s*=',project))
# Target attributes reuse the native-target key; these are references, not additional objects.
refs = set(re.findall(r'\b[A-F0-9]{24}\b',project))
assert refs <= ids, refs-ids
for source in (root/'Sources').glob('*.swift'): assert f'Sources/{source.name}' in project
assert project.count('DEVELOPMENT_TEAM = VB36H697U7') == 6
assert project.count('isa = XCLocalSwiftPackageReference;') == 1 and 'Vendor/KSPlayer' in project
assert project.count('isa = XCSwiftPackageProductDependency;') == 1 and 'productName = KSPlayer;' in project
assert project.count('isa = PBXNativeTarget;') == 3
assert project.count('isa = PBXTargetDependency;') == 2
assert 'CodeSignOnCopy' in project and 'AMSMB2.framework' in project
assert 'XCRemoteSwiftPackageReference' not in project and 'PrivacyInfo.xcprivacy' in project
print('PASS: project references, app sources, privacy resource, three native targets, KSPlayer package, framework embedding, signing team')
# Guard against an absolute LC_ID_DYLIB in either framework configuration.
configurations = re.findall(r'isa = XCBuildConfiguration; buildSettings = \{(.*?)\}; name = (Debug|Release);', project, re.S)
framework_configs = [(settings, name) for settings, name in configurations if 'PRODUCT_NAME = AMSMB2;' in settings]
assert sorted(name for _, name in framework_configs) == ['Debug', 'Release']
for settings, name in framework_configs:
 assert 'DYLIB_INSTALL_NAME_BASE = "@rpath";' in settings, name
 assert 'LD_DYLIB_INSTALL_NAME = "@rpath/$(EXECUTABLE_PATH)";' in settings, name
app_configs = [(settings, name) for settings, name in configurations if 'PRODUCT_NAME = "Video@NAS";' in settings]
assert sorted(name for _, name in app_configs) == ['Debug', 'Release']
for settings, name in app_configs:
 assert '@executable_path/Frameworks' in settings, name
print('PASS: Debug/Release framework install names and app runpaths')

ET.parse(root/'VideoAtNAS.xcodeproj'/'xcshareddata'/'xcschemes'/'VideoAtNAS.xcscheme')
for contents in (root/'Resources'/'Assets.xcassets').rglob('Contents.json'):
 value=json.loads(contents.read_text())
 for key in ['images','layers','assets']:
  for item in value.get(key,[]):
   if 'filename' in item: assert (contents.parent/item['filename']).exists(), (contents,item)
print('PASS: all asset JSON and referenced files')
from PIL import Image
assets=root/'Resources'/'Assets.xcassets'
for stack,size in [('App Icon - Small',(400,240)),('App Icon - Large',(1280,768))]:
 folder=assets/'App Icon & Top Shelf Image.brandassets'/(stack+'.imagestack')
 assert len(json.loads((folder/'Contents.json').read_text())['layers'])>=2
 for img in folder.rglob('*.png'):
  scale=2 if img.stem.endswith('2x') else 1
  with Image.open(img) as im:
   assert im.size==tuple(x*scale for x in size),(img,im.size)
   if 'Background' in img.name: assert im.mode=='RGB'
print('PASS: layered tvOS icon dimensions and opaque backgrounds')
print('Swift compiler, NAS, playback and Apple-TV focus navigation still require Xcode/device validation.')

import hashlib
vendor = root/'Vendor'/'AMSMB2'
provenance = json.loads((root/'Vendor'/'PROVENANCE.json').read_text())
for relative, expected in provenance['files'].items():
 assert hashlib.sha256((vendor/relative).read_bytes()).hexdigest() == expected, relative
manifest = (vendor/'Package.swift').read_text()
assert 'dependencies: []' in manifest and '.package(' not in manifest and '.testTarget(' not in manifest
assert 'type: .dynamic' in manifest
for header in re.findall(r'header "([^"]+)"', (vendor/'Dependencies/libsmb2/include/module.modulemap').read_text()):
 assert (vendor/'Dependencies/libsmb2/include'/header).exists(), header
assert len(list((vendor/'AMSMB2').glob('*.swift'))) == 11
assert list((vendor/'Dependencies/libsmb2/lib').glob('*.c'))
print('PASS: complete AMSMB2/libsmb2 sources, SHA-256 inventory, module-map headers')

ks_manifest = (root/'Vendor/KSPlayer/Package.swift').read_text()
assert 'exact: "6.1.3"' in ks_manifest
assert '.testTarget(' not in ks_manifest
resolved = json.loads((root/'VideoAtNAS.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved').read_text())
assert resolved['pins'][0]['state'] == {'revision': '85b77c589de0360c111de16752db86b60496d70b', 'version': '6.1.3'}
ks_provenance = json.loads((root/'Vendor/KSPlayer-PROVENANCE.json').read_text())
for relative, expected in ks_provenance['files'].items():
 assert hashlib.sha256((root/'Vendor/KSPlayer'/relative).read_bytes()).hexdigest() == expected, relative
assert len(ks_provenance['files']) == len([p for p in (root/'Vendor/KSPlayer').rglob('*') if p.is_file()])
print('PASS: pinned FFmpeg ABI/revision, complete KSPlayer source inventory and SHA-256 checksums')
