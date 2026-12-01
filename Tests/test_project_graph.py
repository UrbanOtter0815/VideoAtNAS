#!/usr/bin/env python3
"""Validate native target dependencies. Requires openstep-parser (development check)."""
from pathlib import Path
import xml.etree.ElementTree as ET
from openstep_parser import OpenStepDecoder
root=Path(__file__).resolve().parents[1]
with (root/'VideoAtNAS.xcodeproj/project.pbxproj').open() as handle:
    project=OpenStepDecoder.ParseFromFile(handle)
objects=project['objects']
targets={v['name']:(k,v) for k,v in objects.items() if v.get('isa')=='PBXNativeTarget'}
assert set(targets)=={'VideoAtNAS','AMSMB2','SMB2Core'}
assert sum(v.get('isa') == 'XCLocalSwiftPackageReference' for v in objects.values()) == 1
assert sum(v.get('isa') == 'XCSwiftPackageProductDependency' for v in objects.values()) == 1
app_id,app=targets['VideoAtNAS'];smb_id,smb=targets['AMSMB2'];core_id,core=targets['SMB2Core']
for owner,target in [(app,smb_id),(smb,core_id)]:
    assert len(owner['dependencies'])==1
    dependency=objects[owner['dependencies'][0]]
    assert dependency['target']==target
    assert objects[dependency['targetProxy']]['remoteGlobalIDString']==target
assert not core['dependencies']
print('PASS: explicit native target graph app -> dynamic AMSMB2 -> static SMB2Core; local KSPlayer package')
def phase(target,isa):
    return next(objects[key] for key in target['buildPhases'] if objects[key]['isa']==isa)
def linked_products(target):
    return [objects[objects[file]['fileRef']]['path'] if 'fileRef' in objects[file] else objects[objects[file]['productRef']]['productName'] for file in phase(target,'PBXFrameworksBuildPhase')['files']]
assert linked_products(app)==['AMSMB2.framework', 'KSPlayer']
assert objects[app['packageProductDependencies'][0]]['productName'] == 'KSPlayer'
assert linked_products(smb)==['libSMB2Core.a']
embed=phase(app,'PBXCopyFilesBuildPhase')
assert str(embed['dstSubfolderSpec'])=='10'
assert len(embed['files'])==1
copy=objects[embed['files'][0]]
assert objects[copy['fileRef']]['path']=='AMSMB2.framework'
assert {'CodeSignOnCopy','RemoveHeadersOnCopy'}<=set(copy['settings']['ATTRIBUTES'])
print('PASS: framework/static archive linking and app framework embedding/signing')
for target,directory,extension in [(app,'Sources','swift'),(smb,'Vendor/AMSMB2/AMSMB2','swift'),(core,'Vendor/AMSMB2/Dependencies/libsmb2/lib','c')]:
    actual={objects[objects[file]['fileRef']]['path'] if 'fileRef' in objects[file] else objects[objects[file]['productRef']]['productName'] for file in phase(target,'PBXSourcesBuildPhase')['files']}
    expected={file.relative_to(root).as_posix() for file in (root/directory).glob('*.'+extension)}
    assert actual==expected,(target['name'],expected-actual,actual-expected)
    for config_id in objects[target['buildConfigurationList']]['buildConfigurations']:
        config=objects[config_id]['buildSettings']
        assert config['DEVELOPMENT_TEAM']=='VB36H697U7'
        if target['name']!='SMB2Core':
            assert '$(BUILT_PRODUCTS_DIR)' in config['FRAMEWORK_SEARCH_PATHS']
            assert any('module.modulemap' in flag for flag in config['OTHER_SWIFT_FLAGS'])
print('PASS: complete source membership, C module search flags and six target signing configurations')
scheme=ET.parse(root/'VideoAtNAS.xcodeproj/xcshareddata/xcschemes/VideoAtNAS.xcscheme')
entries=scheme.findall('./BuildAction/BuildActionEntries/BuildActionEntry/BuildableReference')
assert [entry.attrib['BlueprintIdentifier'] for entry in entries]==[core_id,smb_id,app_id]
print('PASS: shared scheme explicitly builds all three native targets')

# App Debug previously compiled both simulator architectures while SwiftPM
# compiled only the host architecture. Keep Xcode's Debug/Release defaults.
project_settings = objects[project['rootObject']]
for config_id in objects[project_settings['buildConfigurationList']]['buildConfigurations']:
    config = objects[config_id]
    assert config['buildSettings']['ONLY_ACTIVE_ARCH'] == ('YES' if config['name'] == 'Debug' else 'NO')
print('PASS: Debug active architecture matches SwiftPM; Release retains all standard architectures')
# The final app phase edits only embedded copies, then re-signs changed frameworks.
fix=objects[app['buildPhases'][-1]]
assert fix['isa']=='PBXShellScriptBuildPhase'
assert 'fix-framework-identifiers.py' in fix['shellScript']
assert app['buildPhases'].index(next(k for k in app['buildPhases'] if objects[k]['isa']=='PBXCopyFilesBuildPhase')) < len(app['buildPhases'])-1
for config_id in objects[app['buildConfigurationList']]['buildConfigurations']:
    assert objects[config_id]['buildSettings']['ENABLE_USER_SCRIPT_SANDBOXING']=='NO'
print('PASS: framework identifier normalization phase follows embedding in Debug/Release')
