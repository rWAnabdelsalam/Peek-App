#!/usr/bin/env python3
"""Generates Peek.xcodeproj/project.pbxproj. Run from the repo root: python3 scripts/gen_pbxproj.py"""
import os

def i(n):  # stable 24-char object id
    return "PEEC%020X" % n

PROJ, MAIN, PRODUCTS = i(1), i(2), i(3)
G_APP, G_SHARED, G_WIDGET, G_TESTS, G_UITESTS = i(11), i(12), i(13), i(14), i(15)
T_APP, T_WIDGET, T_TESTS, T_UITESTS = i(101), i(102), i(103), i(104)
REF_APP, REF_WIDGET, REF_TESTS, REF_UITESTS = i(201), i(202), i(203), i(204)
BF_EMBED = i(205)
PHASE = {t: (i(t * 10 + 1), i(t * 10 + 2), i(t * 10 + 3)) for t in (101, 102, 103, 104)}  # sources, frameworks, resources
EMBED_PHASE = i(1019)
PROXY_W, PROXY_T, PROXY_U = i(301), i(302), i(303)
DEP_W, DEP_T, DEP_U = i(311), i(312), i(313)
CL_NUMS = (401, 411, 421, 431, 441)
CL_PROJ, CL_APP, CL_WIDGET, CL_TESTS, CL_UITESTS = (i(n) for n in CL_NUMS)

common_base = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "DEVELOPMENT_TEAM": "GY84H977WK",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "IPHONEOS_DEPLOYMENT_TARGET": "26.0",
    "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    # Placeholder reverse-domain prefix. Change this one line to rename every bundle ID and the App Group.
    "PEEK_BUNDLE_PREFIX": "com.gy84h977wk",
    "SDKROOT": "iphoneos",
    "STRING_CATALOG_GENERATE_SYMBOLS": "NO",
    "SWIFT_VERSION": "6.0",
    "SWIFT_APPROACHABLE_CONCURRENCY": "YES",
    "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
    "TARGETED_DEVICE_FAMILY": "1",
}
proj_debug = dict(common_base, **{
    "COPY_PHASE_STRIP": "NO", "DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES",
    "GCC_OPTIMIZATION_LEVEL": "0", "GCC_PREPROCESSOR_DEFINITIONS": ["DEBUG=1", "$(inherited)"],
    "ONLY_ACTIVE_ARCH": "YES", "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)",
    "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
})
proj_release = dict(common_base, **{
    "COPY_PHASE_STRIP": "NO", "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "ENABLE_NS_ASSERTIONS": "NO",
    "SWIFT_COMPILATION_MODE": "wholemodule", "VALIDATE_PRODUCT": "YES",
})
app = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_ENTITLEMENTS": "Config/Peek.entitlements",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "Config/Peek-Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": "Peek",
    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.productivity",
    "INFOPLIST_KEY_NSCameraUsageDescription": "Peek uses the camera only when you choose to photograph an event program. The photo stays on your iPhone.",
    "INFOPLIST_KEY_NSSupportsLiveActivities": "YES",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
    "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(PEEK_BUNDLE_PREFIX).peek",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
}
widget = {
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "ASSETCATALOG_COMPILER_WIDGET_BACKGROUND_COLOR_NAME": "WidgetBackground",
    "CODE_SIGN_ENTITLEMENTS": "Config/PeekWidget.entitlements",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "Config/PeekWidget-Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": "Peek",
    "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(PEEK_BUNDLE_PREFIX).peek.widget",
    "PRODUCT_NAME": "$(TARGET_NAME)",
    "SKIP_INSTALL": "YES",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
}
tests = {
    "BUNDLE_LOADER": "$(TEST_HOST)", "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "1",
    "GENERATE_INFOPLIST_FILE": "YES", "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "$(PEEK_BUNDLE_PREFIX).peek.tests", "PRODUCT_NAME": "$(TARGET_NAME)",
    "SWIFT_DEFAULT_ACTOR_ISOLATION": "MainActor",
    "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Peek.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Peek",
}
uitests = {
    "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "1", "GENERATE_INFOPLIST_FILE": "YES",
    "MARKETING_VERSION": "1.0", "PRODUCT_BUNDLE_IDENTIFIER": "$(PEEK_BUNDLE_PREFIX).peek.uitests",
    "PRODUCT_NAME": "$(TARGET_NAME)", "TEST_TARGET_NAME": "Peek",
}

def q(v):
    if isinstance(v, list):
        return "(\n" + "".join("\t\t\t\t\t%s,\n" % q(x) for x in v) + "\t\t\t\t)"
    s = str(v)
    if s and all(c.isalnum() or c in "._/" for c in s):
        return s
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

def settings(d):
    return "".join("\t\t\t\t%s = %s;\n" % (k, q(d[k])) for k in sorted(d))

out = []
w = out.append
w("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n\n")
w("/* Begin PBXBuildFile section */\n")
w("\t\t%s /* PeekWidgetExtension.appex in Embed Foundation Extensions */ = {isa = PBXBuildFile; fileRef = %s; settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; };\n" % (BF_EMBED, REF_WIDGET))
w("/* End PBXBuildFile section */\n\n/* Begin PBXContainerItemProxy section */\n")
for p, target, name in ((PROXY_W, T_WIDGET, "PeekWidgetExtension"), (PROXY_T, T_APP, "Peek"), (PROXY_U, T_APP, "Peek")):
    w("\t\t%s = {\n\t\t\tisa = PBXContainerItemProxy;\n\t\t\tcontainerPortal = %s;\n\t\t\tproxyType = 1;\n\t\t\tremoteGlobalIDString = %s;\n\t\t\tremoteInfo = %s;\n\t\t};\n" % (p, PROJ, target, name))
w("/* End PBXContainerItemProxy section */\n\n/* Begin PBXCopyFilesBuildPhase section */\n")
w("\t\t%s /* Embed Foundation Extensions */ = {\n\t\t\tisa = PBXCopyFilesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tdstPath = \"\";\n\t\t\tdstSubfolderSpec = 13;\n\t\t\tfiles = (\n\t\t\t\t%s,\n\t\t\t);\n\t\t\tname = \"Embed Foundation Extensions\";\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n" % (EMBED_PHASE, BF_EMBED))
w("/* End PBXCopyFilesBuildPhase section */\n\n/* Begin PBXFileReference section */\n")
w("\t\t%s = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Peek.app; sourceTree = BUILT_PRODUCTS_DIR; };\n" % REF_APP)
w("\t\t%s = {isa = PBXFileReference; explicitFileType = \"wrapper.app-extension\"; includeInIndex = 0; path = PeekWidgetExtension.appex; sourceTree = BUILT_PRODUCTS_DIR; };\n" % REF_WIDGET)
w("\t\t%s = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = PeekTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };\n" % REF_TESTS)
w("\t\t%s = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = PeekUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };\n" % REF_UITESTS)
w("/* End PBXFileReference section */\n\n/* Begin PBXFileSystemSynchronizedRootGroup section */\n")
for g, path in ((G_APP, "Peek"), (G_SHARED, "Shared"), (G_WIDGET, "PeekWidget"), (G_TESTS, "Tests"), (G_UITESTS, "UITests")):
    w("\t\t%s = {\n\t\t\tisa = PBXFileSystemSynchronizedRootGroup;\n\t\t\tpath = %s;\n\t\t\tsourceTree = \"<group>\";\n\t\t};\n" % (g, path))
w("/* End PBXFileSystemSynchronizedRootGroup section */\n\n/* Begin PBXFrameworksBuildPhase section */\n")
for t in (101, 102, 103, 104):
    w("\t\t%s = {\n\t\t\tisa = PBXFrameworksBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n" % PHASE[t][1])
w("/* End PBXFrameworksBuildPhase section */\n\n/* Begin PBXGroup section */\n")
w("\t\t%s = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t);\n\t\t\tsourceTree = \"<group>\";\n\t\t};\n" % (MAIN, G_APP, G_SHARED, G_WIDGET, G_TESTS, G_UITESTS, PRODUCTS))
w("\t\t%s = {\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t);\n\t\t\tname = Products;\n\t\t\tsourceTree = \"<group>\";\n\t\t};\n" % (PRODUCTS, REF_APP, REF_WIDGET, REF_TESTS, REF_UITESTS))
w("/* End PBXGroup section */\n\n/* Begin PBXNativeTarget section */\n")
def target(tid, n, cl, phases, deps, groups, ref, ptype):
    w("\t\t%s = {\n\t\t\tisa = PBXNativeTarget;\n\t\t\tbuildConfigurationList = %s;\n\t\t\tbuildPhases = (\n" % (tid, cl))
    for p in phases: w("\t\t\t\t%s,\n" % p)
    w("\t\t\t);\n\t\t\tbuildRules = (\n\t\t\t);\n\t\t\tdependencies = (\n")
    for d in deps: w("\t\t\t\t%s,\n" % d)
    w("\t\t\t);\n\t\t\tfileSystemSynchronizedGroups = (\n")
    for g in groups: w("\t\t\t\t%s,\n" % g)
    w("\t\t\t);\n\t\t\tname = %s;\n\t\t\tpackageProductDependencies = (\n\t\t\t);\n\t\t\tproductName = %s;\n\t\t\tproductReference = %s;\n\t\t\tproductType = \"%s\";\n\t\t};\n" % (n, n, ref, ptype))
target(T_APP, "Peek", CL_APP, list(PHASE[101]) + [EMBED_PHASE], [DEP_W], [G_APP, G_SHARED], REF_APP, "com.apple.product-type.application")
target(T_WIDGET, "PeekWidgetExtension", CL_WIDGET, PHASE[102], [], [G_WIDGET, G_SHARED], REF_WIDGET, "com.apple.product-type.app-extension")
target(T_TESTS, "PeekTests", CL_TESTS, PHASE[103], [DEP_T], [G_TESTS], REF_TESTS, "com.apple.product-type.bundle.unit-test")
target(T_UITESTS, "PeekUITests", CL_UITESTS, PHASE[104], [DEP_U], [G_UITESTS], REF_UITESTS, "com.apple.product-type.bundle.ui-testing")
w("/* End PBXNativeTarget section */\n\n/* Begin PBXProject section */\n")
w("""\t\t%s = {
\t\t\tisa = PBXProject;
\t\t\tattributes = {
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 2600;
\t\t\t\tLastUpgradeCheck = 2600;
\t\t\t\tTargetAttributes = {
\t\t\t\t\t%s = {
\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;
\t\t\t\t\t};
\t\t\t\t\t%s = {
\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;
\t\t\t\t\t};
\t\t\t\t\t%s = {
\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;
\t\t\t\t\t\tTestTargetID = %s;
\t\t\t\t\t};
\t\t\t\t\t%s = {
\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;
\t\t\t\t\t\tTestTargetID = %s;
\t\t\t\t\t};
\t\t\t\t};
\t\t\t};
\t\t\tbuildConfigurationList = %s;
\t\t\tdevelopmentRegion = en;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (
\t\t\t\ten,
\t\t\t\tar,
\t\t\t\tBase,
\t\t\t);
\t\t\tmainGroup = %s;
\t\t\tminimizedProjectReferenceProxies = 1;
\t\t\tpreferredProjectObjectVersion = 77;
\t\t\tproductRefGroup = %s;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (
\t\t\t\t%s,
\t\t\t\t%s,
\t\t\t\t%s,
\t\t\t\t%s,
\t\t\t);
\t\t};
""" % (PROJ, T_APP, T_WIDGET, T_TESTS, T_APP, T_UITESTS, T_APP, CL_PROJ, MAIN, PRODUCTS, T_APP, T_WIDGET, T_TESTS, T_UITESTS))
w("/* End PBXProject section */\n\n/* Begin PBXResourcesBuildPhase section */\n")
for t in (101, 102, 103, 104):
    w("\t\t%s = {\n\t\t\tisa = PBXResourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n" % PHASE[t][2])
w("/* End PBXResourcesBuildPhase section */\n\n/* Begin PBXSourcesBuildPhase section */\n")
for t in (101, 102, 103, 104):
    w("\t\t%s = {\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t};\n" % PHASE[t][0])
w("/* End PBXSourcesBuildPhase section */\n\n/* Begin PBXTargetDependency section */\n")
for d, t, p in ((DEP_W, T_WIDGET, PROXY_W), (DEP_T, T_APP, PROXY_T), (DEP_U, T_APP, PROXY_U)):
    w("\t\t%s = {\n\t\t\tisa = PBXTargetDependency;\n\t\t\ttarget = %s;\n\t\t\ttargetProxy = %s;\n\t\t};\n" % (d, t, p))
w("/* End PBXTargetDependency section */\n\n/* Begin XCBuildConfiguration section */\n")
configs = []
for cl, debug, release in ((CL_PROJ, proj_debug, proj_release), (CL_APP, app, app), (CL_WIDGET, widget, widget), (CL_TESTS, tests, tests), (CL_UITESTS, uitests, uitests)):
    ids = []
    for k, (name, d) in enumerate((("Debug", debug), ("Release", release))):
        cid = i(int(cl[4:], 16) + k + 1)
        ids.append((cid, name))
        w("\t\t%s /* %s */ = {\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {\n%s\t\t\t};\n\t\t\tname = %s;\n\t\t};\n" % (cid, name, settings(d), name))
    configs.append((cl, ids))
w("/* End XCBuildConfiguration section */\n\n/* Begin XCConfigurationList section */\n")
for cl, ids in configs:
    w("\t\t%s = {\n\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n\t\t\t\t%s,\n\t\t\t\t%s,\n\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t};\n" % (cl, ids[0][0], ids[1][0]))
w("/* End XCConfigurationList section */\n\t};\n\trootObject = %s;\n}\n" % PROJ)
open("Peek.xcodeproj/project.pbxproj", "w").write("".join(out))
print("wrote Peek.xcodeproj/project.pbxproj")
