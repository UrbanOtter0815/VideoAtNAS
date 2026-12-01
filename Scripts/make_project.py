#!/usr/bin/env python3
"""Generate native SMB targets plus the pinned local KSPlayer Swift package."""
from pathlib import Path
import hashlib
root = Path(__file__).resolve().parents[1]
def uid(s): return hashlib.sha256(s.encode()).hexdigest()[:24].upper()
def refs(items): return ','.join(uid(x) for x in items)
objects=[]
def obj(key,text): objects.append(f'{uid(key)} = {{ {text} }};')
def file(path,typ):
    rel=path.relative_to(root).as_posix()
    obj(rel,f'isa = PBXFileReference; lastKnownFileType = {typ}; path = "{rel}"; sourceTree = "<group>";')
    return rel
app_sources=[file(p,'sourcecode.swift') for p in sorted((root/'Sources').glob('*.swift'))]
smb_sources=[file(p,'sourcecode.swift') for p in sorted((root/'Vendor/AMSMB2/AMSMB2').glob('*.swift'))]
c_sources=[file(p,'sourcecode.c.c') for p in sorted((root/'Vendor/AMSMB2/Dependencies/libsmb2/lib').glob('*.c'))]
resources=[file(root/'Resources/Assets.xcassets','folder.assetcatalog'),file(root/'Resources/PrivacyInfo.xcprivacy','text.xml')]
modulemap=file(root/'Vendor/AMSMB2/Dependencies/libsmb2/include/module.modulemap','sourcecode.module-map')
products={'app':('Video@NAS.app','wrapper.application'),'smb':('AMSMB2.framework','wrapper.framework'),'core':('libSMB2Core.a','archive.ar')}
for key,(name,typ) in products.items():
    obj(key+'Product',f'isa = PBXFileReference; explicitFileType = {typ}; includeInIndex = 0; path = "{name}"; sourceTree = BUILT_PRODUCTS_DIR;')
def build_file(key,reference,settings=''):
    obj(key,f'isa = PBXBuildFile; fileRef = {uid(reference)}; {settings}')
    return key
def phase(key,isa,files,extra=''):
    obj(key,f'isa = {isa}; buildActionMask = 2147483647; files = ({refs(files)}); runOnlyForDeploymentPostprocessing = 0; {extra}')
for target,files in [('app',app_sources),('smb',smb_sources),('core',c_sources)]:
    entries=[build_file('compile:'+f,f) for f in files]
    phase(target+'Sources','PBXSourcesBuildPhase',entries)
phase('appResources','PBXResourcesBuildPhase',[build_file('resource:'+f,f) for f in resources])
obj('ksPackage', 'isa = XCLocalSwiftPackageReference; relativePath = Vendor/KSPlayer;')
obj('ksProduct', 'isa = XCSwiftPackageProductDependency; productName = KSPlayer;')
obj('linkKSPlayer', f'isa = PBXBuildFile; productRef = {uid("ksProduct")};')
phase('appFrameworks','PBXFrameworksBuildPhase',[build_file('linkSMB','smbProduct'), 'linkKSPlayer'])
phase('smbFrameworks','PBXFrameworksBuildPhase',[build_file('linkCore','coreProduct')])
phase('coreFrameworks','PBXFrameworksBuildPhase',[])
phase('embedFrameworks','PBXCopyFilesBuildPhase',[build_file('embedSMB','smbProduct','settings = {ATTRIBUTES = (CodeSignOnCopy, RemoveHeadersOnCopy);};')], 'dstPath = ""; dstSubfolderSpec = 10; name = "Embed Frameworks";')
# SwiftPM embeds binary frameworks automatically. Correct malformed upstream
# identifiers after the copy phases and before Xcode signs the outer app.
obj('fixFrameworkIdentifiers', 'isa = PBXShellScriptBuildPhase; buildActionMask = 2147483647; files = (); inputPaths = (); outputPaths = (); runOnlyForDeploymentPostprocessing = 0; alwaysOutOfDate = 1; name = "Validate FFmpeg Framework Identifiers"; shellPath = /bin/sh; shellScript = "set -eu\\n/usr/bin/python3 \\"$SRCROOT/Scripts/fix-framework-identifiers.py\\"\\n";')
for name,children in [('appGroup',app_sources+resources),('smbGroup',smb_sources+[modulemap]),('coreGroup',c_sources),('products',[k+'Product' for k in products])]:
    label={'appGroup':'Video@NAS','smbGroup':'AMSMB2 Sources','coreGroup':'libsmb2 Sources','products':'Products'}[name]
    obj(name,f'isa = PBXGroup; children = ({refs(children)}); name = "{label}"; sourceTree = "<group>";')
obj('mainGroup',f'isa = PBXGroup; children = ({refs(["appGroup","smbGroup","coreGroup","products"])}); sourceTree = "<group>";')
# App -> dynamic AMSMB2 framework -> static C library. These are actual target edges.
for owner,dependency in [('app','smb'),('smb','core')]:
    key=owner+'DependsOn'+dependency
    obj(key+'Proxy',f'isa = PBXContainerItemProxy; containerPortal = {uid("project")}; proxyType = 1; remoteGlobalIDString = {uid(dependency+"Target")}; remoteInfo = {"AMSMB2" if dependency=="smb" else "SMB2Core"};')
    obj(key,f'isa = PBXTargetDependency; target = {uid(dependency+"Target")}; targetProxy = {uid(key+"Proxy")};')
header_base='$(SRCROOT)/Vendor/AMSMB2/Dependencies/libsmb2'
headers='HEADER_SEARCH_PATHS = ("$(inherited)", "'+header_base+'/include", "'+header_base+'/include/apple", "'+header_base+'/include/smb2", "'+header_base+'/lib");'
swift_module_flags='''SWIFT_INCLUDE_PATHS = ("$(inherited)", "$(SRCROOT)/Vendor/AMSMB2/Dependencies/libsmb2/include");
OTHER_SWIFT_FLAGS = ("$(inherited)", "-Xcc", "-fmodule-map-file=$(SRCROOT)/Vendor/AMSMB2/Dependencies/libsmb2/include/module.modulemap");
FRAMEWORK_SEARCH_PATHS = ("$(inherited)", "$(BUILT_PRODUCTS_DIR)");'''
common='''CODE_SIGN_STYLE = Automatic; DEVELOPMENT_TEAM = VB36H697U7;
TARGETED_DEVICE_FAMILY = 3; SUPPORTED_PLATFORMS = "appletvos appletvsimulator";
SWIFT_VERSION = 5.0; SWIFT_STRICT_CONCURRENCY = minimal; ENABLE_USER_SCRIPT_SANDBOXING = YES;'''
for kind in ['project','app','smb','core']:
    for config in ['Debug','Release']:
        if kind=='project':
            settings='CLANG_ENABLE_MODULES = YES; ALWAYS_SEARCH_USER_PATHS = NO; TVOS_DEPLOYMENT_TARGET = 17.0; SDKROOT = appletvos; GCC_C_LANGUAGE_STANDARD = gnu11;'
            settings+=' ONLY_ACTIVE_ARCH = YES; SWIFT_OPTIMIZATION_LEVEL = "-Onone"; DEBUG_INFORMATION_FORMAT = dwarf;' if config=='Debug' else ' ONLY_ACTIVE_ARCH = NO; SWIFT_OPTIMIZATION_LEVEL = "-O"; DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";'
        elif kind=='app':
            settings=common.replace('ENABLE_USER_SCRIPT_SANDBOXING = YES;', 'ENABLE_USER_SCRIPT_SANDBOXING = NO;')+headers+swift_module_flags+'''
ASSETCATALOG_COMPILER_APPICON_NAME = "App Icon & Top Shelf Image";
PRODUCT_BUNDLE_IDENTIFIER = de.stephanstumpf.VideoAtNAS;
PRODUCT_NAME = "Video@NAS"; MARKETING_VERSION = 1.0; CURRENT_PROJECT_VERSION = 53;
INFOPLIST_FILE = Resources/Info.plist; GENERATE_INFOPLIST_FILE = NO;
SWIFT_EMIT_LOC_STRINGS = YES; LD_RUNPATH_SEARCH_PATHS = "$(inherited) @executable_path/Frameworks";
OTHER_LDFLAGS = "$(inherited) -lsqlite3";'''
        elif kind=='smb':
            settings=common+headers+swift_module_flags+'''
PRODUCT_NAME = AMSMB2; PRODUCT_MODULE_NAME = AMSMB2;
PRODUCT_BUNDLE_IDENTIFIER = de.stephanstumpf.VideoAtNAS.AMSMB2;
DEFINES_MODULE = YES; GENERATE_INFOPLIST_FILE = YES; SKIP_INSTALL = YES;
SWIFT_INSTALL_OBJC_HEADER = YES; SWIFT_UPCOMING_FEATURE_EXISTENTIAL_ANY = YES;
LD_RUNPATH_SEARCH_PATHS = "$(inherited) @loader_path/Frameworks @executable_path/Frameworks";
DYLIB_INSTALL_NAME_BASE = "@rpath";
LD_DYLIB_INSTALL_NAME = "@rpath/$(EXECUTABLE_PATH)";
INSTALL_PATH = "$(LOCAL_LIBRARY_DIR)/Frameworks";'''
        else:
            settings=common+headers+'''
PRODUCT_NAME = SMB2Core; SKIP_INSTALL = YES;
GCC_PREPROCESSOR_DEFINITIONS = ("$(inherited)", "HAVE_CONFIG_H=1", "_U_=__attribute__((unused))");'''
        obj(kind+config,f'isa = XCBuildConfiguration; buildSettings = {{{settings}}}; name = {config};')
    obj(kind+'Configs',f'isa = XCConfigurationList; buildConfigurations = ({refs([kind+"Debug",kind+"Release"])}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
target_info={'app':('VideoAtNAS','Video@NAS','com.apple.product-type.application',['appSources','appFrameworks','appResources','embedFrameworks','fixFrameworkIdentifiers'],['appDependsOnsmb']),
             'smb':('AMSMB2','AMSMB2','com.apple.product-type.framework',['smbSources','smbFrameworks'],['smbDependsOncore']),
             'core':('SMB2Core','SMB2Core','com.apple.product-type.library.static',['coreSources','coreFrameworks'],[])}
for key,(name,product,typ,phases,deps) in target_info.items():
    obj(key+'Target',f'isa = PBXNativeTarget; buildConfigurationList = {uid(key+"Configs")}; buildPhases = ({refs(phases)}); buildRules = (); dependencies = ({refs(deps)}); name = {name}; productName = "{product}"; productReference = {uid(key+"Product")}; productType = "{typ}"; {'packageProductDependencies = (' + uid('ksProduct') + ');' if key == 'app' else ''}')
attrs=''.join(f'{uid(k+"Target")} = {{CreatedOnToolsVersion = 27.1; DevelopmentTeam = VB36H697U7; ProvisioningStyle = Automatic;}};' for k in target_info)
obj('project',f'''isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = YES; LastUpgradeCheck = 2700; TargetAttributes = {{{attrs}}};}}; buildConfigurationList = {uid("projectConfigs")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = de; hasScannedForEncodings = 0; knownRegions = (de,en,Base); mainGroup = {uid("mainGroup")}; productRefGroup = {uid("products")}; projectDirPath = ""; projectRoot = ""; packageReferences = ({uid("ksPackage")}); targets = ({refs([k+"Target" for k in target_info])});''')
project=root/'VideoAtNAS.xcodeproj';project.mkdir(exist_ok=True)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{ archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n'+'\n'.join(objects)+f'\n}}; rootObject = {uid("project")}; }}\n')
schemes=project/'xcshareddata/xcschemes';schemes.mkdir(parents=True,exist_ok=True)
def buildable(key):
    name=target_info[key][0];product=products[key][0]
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{uid(key+"Target")}" BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:VideoAtNAS.xcodeproj"/>'
entries=''.join(f'<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{buildable(k)}</BuildActionEntry>' for k in ['core','smb','app'])
(schemes/'VideoAtNAS.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2700" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>{entries}</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" shouldUseLaunchSchemeArgsEnv="YES"><Testables/></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{buildable("app")}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{buildable("app")}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>''')
print(f'Generated native targets: SMB2Core ({len(c_sources)} C files), AMSMB2 ({len(smb_sources)} Swift files), VideoAtNAS ({len(app_sources)} Swift files).')

workspace = project/'project.xcworkspace'
workspace.mkdir(exist_ok=True)
(workspace/'contents.xcworkspacedata').write_text('<?xml version="1.0" encoding="UTF-8"?><Workspace version="1.0"><FileRef location="self:"></FileRef></Workspace>\n')
