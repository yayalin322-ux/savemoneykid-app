#!/usr/bin/env python3
"""產生 SaveMoneyKid.xcodeproj/project.pbxproj。

用確定性 ID,重跑結果不變。產生後直接用 Xcode 打開
SaveMoneyKid.xcodeproj 即可,App 與 Widget target 已接好。
"""
import hashlib

def oid(name: str) -> str:
    return hashlib.md5(f"smk::{name}".encode()).hexdigest()[:24].upper()

APP_SOURCES = [
    "SaveMoneyKidApp.swift", "Theme.swift", "Models.swift",
    "OnboardingView.swift", "LegalView.swift", "HomeView.swift", "ProductDetailView.swift",
    "CarrierView.swift", "SettingsView.swift", "LocalStore.swift", "ProductService.swift", "ImageCache.swift", "ExpenseViews.swift", "CartView.swift", "CatalogNavigation.swift", "DealTopics.swift", "CarrierCode.swift", "WeeklyReviewView.swift", "FeedbackView.swift", "AuthManager.swift", "SyncService.swift", "ReceiptQR.swift", "ReceiptImportView.swift", "AppearanceMode.swift", "AppLockState.swift", "AppLock.swift", "AppPasscodePolicy.swift", "AppPasscodeStorage.swift",
]
APP_ASSETS = ["MascotAssets.xcassets"]
WIDGET_SOURCES = ["SaveMoneyKidWidget.swift", "../SaveMoneyKid/CarrierCode.swift"]

L = []
def emit(s=""):
    L.append(s)

emit("// !$*UTF8*$!")
emit("{")
emit("\tarchiveVersion = 1;")
emit("\tclasses = {")
emit("\t};")
emit("\tobjectVersion = 56;")
emit("\tobjects = {")
emit()

# ---- PBXBuildFile ----
emit("/* Begin PBXBuildFile section */")
for f in APP_SOURCES + WIDGET_SOURCES:
    emit(f'\t\t{oid("bf:"+f)} /* {f} in Sources */ = {{isa = PBXBuildFile; fileRef = {oid("fr:"+f)} /* {f} */; }};')
for asset in APP_ASSETS:
    emit(f'\t\t{oid("bf:"+asset)} /* {asset} in Resources */ = {{isa = PBXBuildFile; fileRef = {oid("fr:"+asset)} /* {asset} */; }};')
emit(f'\t\t{oid("bf:embed-appex")} /* SaveMoneyKidWidget.appex in Embed App Extensions */ = {{isa = PBXBuildFile; fileRef = {oid("prod:widget")} /* SaveMoneyKidWidget.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};')
emit(f'\t\t{oid("bf:gsignin")} /* GoogleSignIn in Frameworks */ = {{isa = PBXBuildFile; productRef = {oid("spmprod:gsignin")} /* GoogleSignIn */; }};')
emit("/* End PBXBuildFile section */")
emit()

# ---- PBXContainerItemProxy ----
emit("/* Begin PBXContainerItemProxy section */")
emit(f'\t\t{oid("proxy:widget")} /* PBXContainerItemProxy */ = {{')
emit("\t\t\tisa = PBXContainerItemProxy;")
emit(f'\t\t\tcontainerPortal = {oid("project")} /* Project object */;')
emit("\t\t\tproxyType = 1;")
emit(f'\t\t\tremoteGlobalIDString = {oid("target:widget")};')
emit("\t\t\tremoteInfo = SaveMoneyKidWidget;")
emit("\t\t};")
emit("/* End PBXContainerItemProxy section */")
emit()

# ---- PBXCopyFilesBuildPhase ----
emit("/* Begin PBXCopyFilesBuildPhase section */")
emit(f'\t\t{oid("phase:embed")} /* Embed App Extensions */ = {{')
emit("\t\t\tisa = PBXCopyFilesBuildPhase;")
emit("\t\t\tbuildActionMask = 2147483647;")
emit('\t\t\tdstPath = "";')
emit("\t\t\tdstSubfolderSpec = 13;")
emit("\t\t\tfiles = (")
emit(f'\t\t\t\t{oid("bf:embed-appex")} /* SaveMoneyKidWidget.appex in Embed App Extensions */,')
emit("\t\t\t);")
emit('\t\t\tname = "Embed App Extensions";')
emit("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
emit("\t\t};")
emit("/* End PBXCopyFilesBuildPhase section */")
emit()

# ---- PBXFileReference ----
emit("/* Begin PBXFileReference section */")
for f in APP_SOURCES:
    emit(f'\t\t{oid("fr:"+f)} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {f}; sourceTree = "<group>"; }};')
for f in WIDGET_SOURCES:
    emit(f'\t\t{oid("fr:"+f)} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {f}; sourceTree = "<group>"; }};')
for asset in APP_ASSETS:
    emit(f'\t\t{oid("fr:"+asset)} /* {asset} */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = {asset}; sourceTree = "<group>"; }};')
emit(f'\t\t{oid("fr:app-plist")} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};')
emit(f'\t\t{oid("fr:widget-plist")} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};')
emit(f'\t\t{oid("prod:app")} /* SaveMoneyKid.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = SaveMoneyKid.app; sourceTree = BUILT_PRODUCTS_DIR; }};')
emit(f'\t\t{oid("prod:widget")} /* SaveMoneyKidWidget.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = SaveMoneyKidWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; }};')
emit("/* End PBXFileReference section */")
emit()

# ---- PBXFrameworksBuildPhase ----
emit("/* Begin PBXFrameworksBuildPhase section */")
for t in ("app", "widget"):
    emit(f'\t\t{oid("phase:fw:"+t)} /* Frameworks */ = {{')
    emit("\t\t\tisa = PBXFrameworksBuildPhase;")
    emit("\t\t\tbuildActionMask = 2147483647;")
    emit("\t\t\tfiles = (")
    if t == "app":
        emit(f'\t\t\t\t{oid("bf:gsignin")} /* GoogleSignIn in Frameworks */,')
    emit("\t\t\t);")
    emit("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    emit("\t\t};")
emit("/* End PBXFrameworksBuildPhase section */")
emit()

# ---- PBXGroup ----
emit("/* Begin PBXGroup section */")
emit(f'\t\t{oid("group:main")} = {{')
emit("\t\t\tisa = PBXGroup;")
emit("\t\t\tchildren = (")
emit(f'\t\t\t\t{oid("group:app")} /* SaveMoneyKid */,')
emit(f'\t\t\t\t{oid("group:widget")} /* SaveMoneyKidWidget */,')
emit(f'\t\t\t\t{oid("group:products")} /* Products */,')
emit("\t\t\t);")
emit('\t\t\tsourceTree = "<group>";')
emit("\t\t};")
emit(f'\t\t{oid("group:app")} /* SaveMoneyKid */ = {{')
emit("\t\t\tisa = PBXGroup;")
emit("\t\t\tchildren = (")
for f in APP_SOURCES:
    emit(f'\t\t\t\t{oid("fr:"+f)} /* {f} */,')
for asset in APP_ASSETS:
    emit(f'\t\t\t\t{oid("fr:"+asset)} /* {asset} */,')
emit(f'\t\t\t\t{oid("fr:app-plist")} /* Info.plist */,')
emit("\t\t\t);")
emit("\t\t\tpath = SaveMoneyKid;")
emit('\t\t\tsourceTree = "<group>";')
emit("\t\t};")
emit(f'\t\t{oid("group:widget")} /* SaveMoneyKidWidget */ = {{')
emit("\t\t\tisa = PBXGroup;")
emit("\t\t\tchildren = (")
for f in WIDGET_SOURCES:
    emit(f'\t\t\t\t{oid("fr:"+f)} /* {f} */,')
emit(f'\t\t\t\t{oid("fr:widget-plist")} /* Info.plist */,')
emit("\t\t\t);")
emit("\t\t\tpath = SaveMoneyKidWidget;")
emit('\t\t\tsourceTree = "<group>";')
emit("\t\t};")
emit(f'\t\t{oid("group:products")} /* Products */ = {{')
emit("\t\t\tisa = PBXGroup;")
emit("\t\t\tchildren = (")
emit(f'\t\t\t\t{oid("prod:app")} /* SaveMoneyKid.app */,')
emit(f'\t\t\t\t{oid("prod:widget")} /* SaveMoneyKidWidget.appex */,')
emit("\t\t\t);")
emit("\t\t\tname = Products;")
emit('\t\t\tsourceTree = "<group>";')
emit("\t\t};")
emit("/* End PBXGroup section */")
emit()

# ---- PBXNativeTarget ----
emit("/* Begin PBXNativeTarget section */")
emit(f'\t\t{oid("target:app")} /* SaveMoneyKid */ = {{')
emit("\t\t\tisa = PBXNativeTarget;")
emit(f'\t\t\tbuildConfigurationList = {oid("cl:app")} /* Build configuration list for PBXNativeTarget "SaveMoneyKid" */;')
emit("\t\t\tbuildPhases = (")
emit(f'\t\t\t\t{oid("phase:src:app")} /* Sources */,')
emit(f'\t\t\t\t{oid("phase:fw:app")} /* Frameworks */,')
emit(f'\t\t\t\t{oid("phase:res:app")} /* Resources */,')
emit(f'\t\t\t\t{oid("phase:embed")} /* Embed App Extensions */,')
emit("\t\t\t);")
emit("\t\t\tbuildRules = (")
emit("\t\t\t);")
emit("\t\t\tdependencies = (")
emit(f'\t\t\t\t{oid("dep:widget")} /* PBXTargetDependency */,')
emit("\t\t\t);")
emit("\t\t\tname = SaveMoneyKid;")
emit("\t\t\tpackageProductDependencies = (")
emit(f'\t\t\t\t{oid("spmprod:gsignin")} /* GoogleSignIn */,')
emit("\t\t\t);")
emit(f'\t\t\tproductReference = {oid("prod:app")} /* SaveMoneyKid.app */;')
emit('\t\t\tproductType = "com.apple.product-type.application";')
emit("\t\t};")
emit(f'\t\t{oid("target:widget")} /* SaveMoneyKidWidget */ = {{')
emit("\t\t\tisa = PBXNativeTarget;")
emit(f'\t\t\tbuildConfigurationList = {oid("cl:widget")} /* Build configuration list for PBXNativeTarget "SaveMoneyKidWidget" */;')
emit("\t\t\tbuildPhases = (")
emit(f'\t\t\t\t{oid("phase:src:widget")} /* Sources */,')
emit(f'\t\t\t\t{oid("phase:fw:widget")} /* Frameworks */,')
emit(f'\t\t\t\t{oid("phase:res:widget")} /* Resources */,')
emit("\t\t\t);")
emit("\t\t\tbuildRules = (")
emit("\t\t\t);")
emit("\t\t\tdependencies = (")
emit("\t\t\t);")
emit("\t\t\tname = SaveMoneyKidWidget;")
emit(f'\t\t\tproductReference = {oid("prod:widget")} /* SaveMoneyKidWidget.appex */;')
emit('\t\t\tproductType = "com.apple.product-type.app-extension";')
emit("\t\t};")
emit("/* End PBXNativeTarget section */")
emit()

# ---- PBXProject ----
emit("/* Begin PBXProject section */")
emit(f'\t\t{oid("project")} /* Project object */ = {{')
emit("\t\t\tisa = PBXProject;")
emit("\t\t\tattributes = {")
emit('\t\t\t\tBuildIndependentTargetsInParallel = 1;')
emit('\t\t\t\tLastSwiftUpdateCheck = 1520;')
emit('\t\t\t\tLastUpgradeCheck = 1520;')
emit("\t\t\t\tTargetAttributes = {")
emit(f'\t\t\t\t\t{oid("target:app")} = {{')
emit('\t\t\t\t\t\tCreatedOnToolsVersion = 15.2;')
emit("\t\t\t\t\t};")
emit(f'\t\t\t\t\t{oid("target:widget")} = {{')
emit('\t\t\t\t\t\tCreatedOnToolsVersion = 15.2;')
emit("\t\t\t\t\t};")
emit("\t\t\t\t};")
emit("\t\t\t};")
emit(f'\t\t\tbuildConfigurationList = {oid("cl:project")} /* Build configuration list for PBXProject "SaveMoneyKid" */;')
emit('\t\t\tcompatibilityVersion = "Xcode 14.0";')
emit('\t\t\tdevelopmentRegion = en;')
emit("\t\t\thasScannedForEncodings = 0;")
emit("\t\t\tknownRegions = (")
emit("\t\t\t\ten,")
emit("\t\t\t\tBase,")
emit("\t\t\t);")
emit(f'\t\t\tmainGroup = {oid("group:main")};')
emit("\t\t\tpackageReferences = (")
emit(f'\t\t\t\t{oid("spmpkg:gsignin")} /* XCRemoteSwiftPackageReference "GoogleSignIn-iOS" */,')
emit("\t\t\t);")
emit(f'\t\t\tproductRefGroup = {oid("group:products")} /* Products */;')
emit('\t\t\tprojectDirPath = "";')
emit('\t\t\tprojectRoot = "";')
emit("\t\t\ttargets = (")
emit(f'\t\t\t\t{oid("target:app")} /* SaveMoneyKid */,')
emit(f'\t\t\t\t{oid("target:widget")} /* SaveMoneyKidWidget */,')
emit("\t\t\t);")
emit("\t\t};")
emit("/* End PBXProject section */")
emit()

emit("/* Begin XCRemoteSwiftPackageReference section */")
emit(f'\t\t{oid("spmpkg:gsignin")} /* XCRemoteSwiftPackageReference "GoogleSignIn-iOS" */ = {{')
emit("\t\t\tisa = XCRemoteSwiftPackageReference;")
emit('\t\t\trepositoryURL = "https://github.com/google/GoogleSignIn-iOS";')
emit("\t\t\trequirement = {")
emit("\t\t\t\tkind = upToNextMajorVersion;")
emit("\t\t\t\tminimumVersion = 7.0.0;")
emit("\t\t\t};")
emit("\t\t};")
emit("/* End XCRemoteSwiftPackageReference section */")
emit()
emit("/* Begin XCSwiftPackageProductDependency section */")
emit(f'\t\t{oid("spmprod:gsignin")} /* GoogleSignIn */ = {{')
emit("\t\t\tisa = XCSwiftPackageProductDependency;")
emit(f'\t\t\tpackage = {oid("spmpkg:gsignin")} /* XCRemoteSwiftPackageReference "GoogleSignIn-iOS" */;')
emit("\t\t\tproductName = GoogleSignIn;")
emit("\t\t};")
emit("/* End XCSwiftPackageProductDependency section */")
emit()

# ---- XCRemoteSwiftPackageReference ----
emit("/* Begin XCRemoteSwiftPackageReference section */")
emit(f'\t\t{oid("spmpkg:gsignin")} /* XCRemoteSwiftPackageReference "GoogleSignIn-iOS" */ = {{')
emit("\t\t\tisa = XCRemoteSwiftPackageReference;")
emit('\t\t\trepositoryURL = "https://github.com/google/GoogleSignIn-iOS";')
emit("\t\t\trequirement = {")
emit("\t\t\t\tkind = upToNextMajorVersion;")
emit("\t\t\t\tminimumVersion = 7.0.0;")
emit("\t\t\t};")
emit("\t\t};")
emit("/* End XCRemoteSwiftPackageReference section */")
emit()

# ---- XCSwiftPackageProductDependency ----
emit("/* Begin XCSwiftPackageProductDependency section */")
emit(f'\t\t{oid("spmprod:gsignin")} /* GoogleSignIn */ = {{')
emit("\t\t\tisa = XCSwiftPackageProductDependency;")
emit(f'\t\t\tpackage = {oid("spmpkg:gsignin")} /* XCRemoteSwiftPackageReference "GoogleSignIn-iOS" */;')
emit("\t\t\tproductName = GoogleSignIn;")
emit("\t\t};")
emit("/* End XCSwiftPackageProductDependency section */")
emit()

# ---- PBXResourcesBuildPhase ----
emit("/* Begin PBXResourcesBuildPhase section */")
for t in ("app", "widget"):
    emit(f'\t\t{oid("phase:res:"+t)} /* Resources */ = {{')
    emit("\t\t\tisa = PBXResourcesBuildPhase;")
    emit("\t\t\tbuildActionMask = 2147483647;")
    emit("\t\t\tfiles = (")
    if t == "app":
        for asset in APP_ASSETS:
            emit(f'\t\t\t\t{oid("bf:"+asset)} /* {asset} in Resources */,')
    emit("\t\t\t);")
    emit("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    emit("\t\t};")
emit("/* End PBXResourcesBuildPhase section */")
emit()

# ---- PBXSourcesBuildPhase ----
emit("/* Begin PBXSourcesBuildPhase section */")
emit(f'\t\t{oid("phase:src:app")} /* Sources */ = {{')
emit("\t\t\tisa = PBXSourcesBuildPhase;")
emit("\t\t\tbuildActionMask = 2147483647;")
emit("\t\t\tfiles = (")
for f in APP_SOURCES:
    emit(f'\t\t\t\t{oid("bf:"+f)} /* {f} in Sources */,')
emit("\t\t\t);")
emit("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
emit("\t\t};")
emit(f'\t\t{oid("phase:src:widget")} /* Sources */ = {{')
emit("\t\t\tisa = PBXSourcesBuildPhase;")
emit("\t\t\tbuildActionMask = 2147483647;")
emit("\t\t\tfiles = (")
for f in WIDGET_SOURCES:
    emit(f'\t\t\t\t{oid("bf:"+f)} /* {f} in Sources */,')
emit("\t\t\t);")
emit("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
emit("\t\t};")
emit("/* End PBXSourcesBuildPhase section */")
emit()

# ---- PBXTargetDependency ----
emit("/* Begin PBXTargetDependency section */")
emit(f'\t\t{oid("dep:widget")} /* PBXTargetDependency */ = {{')
emit("\t\t\tisa = PBXTargetDependency;")
emit(f'\t\t\ttarget = {oid("target:widget")} /* SaveMoneyKidWidget */;')
emit(f'\t\t\ttargetProxy = {oid("proxy:widget")} /* PBXContainerItemProxy */;')
emit("\t\t};")
emit("/* End PBXTargetDependency section */")
emit()

# ---- XCBuildConfiguration ----
PROJECT_COMMON = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ANALYZER_NONNULL": "YES",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_TESTABILITY_debug": "YES",
    "GCC_C_LANGUAGE_STANDARD": "gnu17",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "SDKROOT": "iphoneos",
    "SWIFT_VERSION": "5.0",
}
APP_SETTINGS = {
    "CODE_SIGN_ENTITLEMENTS": "SaveMoneyKid/SaveMoneyKid.entitlements",
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "42",
    "INFOPLIST_FILE": "SaveMoneyKid/Info.plist",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "MARKETING_VERSION": "0.6.7",
    "PRODUCT_BUNDLE_IDENTIFIER": "tw.savemoneykid.app",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
    "ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES": "YES",
}
WIDGET_SETTINGS = {
    "CODE_SIGN_ENTITLEMENTS": "SaveMoneyKidWidget/SaveMoneyKidWidget.entitlements",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "42",
    "INFOPLIST_FILE": "SaveMoneyKidWidget/Info.plist",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
    "MARKETING_VERSION": "0.6.7",
    "PRODUCT_BUNDLE_IDENTIFIER": "tw.savemoneykid.app.widget",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SKIP_INSTALL": "YES",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
}

def emit_config(key, name, settings, product=None):
    emit(f'\t\t{oid(key)} /* {name} */ = {{')
    emit("\t\t\tisa = XCBuildConfiguration;")
    emit("\t\t\tbuildSettings = {")
    for k in sorted(settings):
        value = settings[k]
        if any(ch in value for ch in '() '):
            value = '"' + value + '"'
        emit(f'\t\t\t\t{k} = {value};')
    emit("\t\t\t};")
    emit(f'\t\t\tname = {name};')
    emit("\t\t};")

def cfg_variant(base, cfg):
    out = {}
    for k, v in base.items():
        if k.endswith("_debug") or k.endswith("_release"):
            kk, when = k.rsplit("_", 1)
            if when == cfg.lower():
                out[kk] = v
        else:
            out[k] = v
    return out

emit("/* Begin XCBuildConfiguration section */")
for cfg in ("Debug", "Release"):
    emit_config(f"cfg:project:{cfg}", cfg, cfg_variant(PROJECT_COMMON, cfg))
    emit_config(f"cfg:app:{cfg}", cfg, cfg_variant({**PROJECT_COMMON, **APP_SETTINGS}, cfg))
    emit_config(f"cfg:widget:{cfg}", cfg, cfg_variant({**PROJECT_COMMON, **WIDGET_SETTINGS}, cfg))
emit("/* End XCBuildConfiguration section */")
emit()

# ---- XCConfigurationList ----
emit("/* Begin XCConfigurationList section */")
for key, name in (("cl:project", 'PBXProject "SaveMoneyKid"'),
                  ("cl:app", 'PBXNativeTarget "SaveMoneyKid"'),
                  ("cl:widget", 'PBXNativeTarget "SaveMoneyKidWidget"')):
    owner = {"cl:project": "cfg:project", "cl:app": "cfg:app", "cl:widget": "cfg:widget"}[key]
    emit(f'\t\t{oid(key)} /* Build configuration list for {name} */ = {{')
    emit("\t\t\tisa = XCConfigurationList;")
    emit("\t\t\tbuildConfigurations = (")
    emit(f'\t\t\t\t{oid(owner+":Debug")} /* Debug */,')
    emit(f'\t\t\t\t{oid(owner+":Release")} /* Release */,')
    emit("\t\t\t);")
    emit("\t\t\tdefaultConfigurationIsVisible = 0;")
    emit("\t\t\tdefaultConfigurationName = Release;")
    emit("\t\t};")
emit("/* End XCConfigurationList section */")

emit()
emit("\t};")
emit(f'\trootObject = {oid("project")} /* Project object */;')
emit("}")

import os, sys
out = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   "SaveMoneyKid.xcodeproj", "project.pbxproj")
os.makedirs(os.path.dirname(out), exist_ok=True)
with open(out, "w") as fh:
    fh.write("\n".join(L) + "\n")
print(f"wrote {out} ({len(L)} lines)")
