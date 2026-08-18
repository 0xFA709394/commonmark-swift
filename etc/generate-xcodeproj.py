#!/usr/bin/env python3
"""生成 CommonMark.xcodeproj(库工程,集成全部单元测试)。

无第三方依赖,直接产出 pbxproj(Xcode 16+ objectVersion 70,
使用 PBXFileSystemSynchronizedRootGroup 同步源码目录,新增文件自动入工程)。
多平台工程:SDKROOT=auto,同时支持 macOS 13+ 与 iOS 16+(与 Package.swift 一致),
framework 与单元测试均可在 macOS / iOS 模拟器上构建运行。

用法:python3 etc/generate-xcodeproj.py
产出:CommonMark.xcodeproj/(12 framework targets + 12 test bundles + CommonMark-All scheme)
"""

import hashlib
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_NAME = "CommonMark"
PROJ_DIR = os.path.join(ROOT, PROJECT_NAME + ".xcodeproj")

# (target name, source dir, kind, [dependency target names])
# kind: "framework" | "test"
# CommonMarkTestUtil 依赖 XCTest(测试支持库):ENABLE_TESTING_SEARCH_PATHS 提供
# 各平台(PLATFORM_DIR)的测试框架搜索路径,再经 OTHER_LDFLAGS 按当前平台链接 XCTest,
# 避免显式文件引用写死 macOS 路径导致 iOS 构建失败。
EXTRA_SETTINGS = {
    "CommonMarkTestUtil": (
        "ENABLE_TESTING_SEARCH_PATHS = YES;\n"
        '\t\t\t\tOTHER_LDFLAGS = "-framework XCTest";'
    ),
    "CommonMarkHTMLParserC": (
        'MODULEMAP_FILE = "$(SRCROOT)/Sources/CommonMarkHTMLParserC/module.modulemap";\n'
        '\t\t\t\tOTHER_LDFLAGS = "-lxml2";'
    ),
}

TARGETS = [
    ("CommonMarkHTMLParserC", "Sources/CommonMarkHTMLParserC", "framework", []),
    ("CommonMark", "Sources/CommonMark", "framework", ["CommonMarkHTMLParserC"]),
    ("CommonMarkTestUtil", "Sources/CommonMarkTestUtil", "framework", ["CommonMark"]),
    ("CommonMarkExtAutolink", "Sources/CommonMarkExtAutolink", "framework", ["CommonMark"]),
    ("CommonMarkExtFootnotes", "Sources/CommonMarkExtFootnotes", "framework", ["CommonMark"]),
    ("CommonMarkExtGFMAlerts", "Sources/CommonMarkExtGFMAlerts", "framework", ["CommonMark"]),
    ("CommonMarkExtGFMStrikethrough", "Sources/CommonMarkExtGFMStrikethrough", "framework", ["CommonMark"]),
    ("CommonMarkExtGFMTables", "Sources/CommonMarkExtGFMTables", "framework", ["CommonMark"]),
    ("CommonMarkExtHeadingAnchor", "Sources/CommonMarkExtHeadingAnchor", "framework", ["CommonMark"]),
    ("CommonMarkExtImageAttributes", "Sources/CommonMarkExtImageAttributes", "framework", ["CommonMark"]),
    ("CommonMarkExtIns", "Sources/CommonMarkExtIns", "framework", ["CommonMark"]),
    ("CommonMarkExtTaskListItems", "Sources/CommonMarkExtTaskListItems", "framework", ["CommonMark"]),
    ("CommonMarkExtYAMLFrontMatter", "Sources/CommonMarkExtYAMLFrontMatter", "framework", ["CommonMark"]),
    ("CommonMarkUI", "Sources/CommonMarkUI", "framework", ["CommonMark", "CommonMarkExtAutolink", "CommonMarkExtFootnotes", "CommonMarkExtGFMAlerts", "CommonMarkExtGFMStrikethrough", "CommonMarkExtGFMTables", "CommonMarkExtHeadingAnchor", "CommonMarkExtImageAttributes", "CommonMarkExtIns", "CommonMarkExtTaskListItems", "CommonMarkExtYAMLFrontMatter"]),
    ("CommonMarkTests", "Tests/CommonMarkTests", "test", ["CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtAutolinkTests", "Tests/CommonMarkExtAutolinkTests", "test", ["CommonMarkExtAutolink", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtFootnotesTests", "Tests/CommonMarkExtFootnotesTests", "test", ["CommonMarkExtFootnotes", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtGFMAlertsTests", "Tests/CommonMarkExtGFMAlertsTests", "test", ["CommonMarkExtGFMAlerts", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtGFMStrikethroughTests", "Tests/CommonMarkExtGFMStrikethroughTests", "test", ["CommonMarkExtGFMStrikethrough", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtGFMTablesTests", "Tests/CommonMarkExtGFMTablesTests", "test", ["CommonMarkExtGFMTables", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtHeadingAnchorTests", "Tests/CommonMarkExtHeadingAnchorTests", "test", ["CommonMarkExtHeadingAnchor", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtImageAttributesTests", "Tests/CommonMarkExtImageAttributesTests", "test", ["CommonMarkExtImageAttributes", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtInsTests", "Tests/CommonMarkExtInsTests", "test", ["CommonMarkExtIns", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtTaskListItemsTests", "Tests/CommonMarkExtTaskListItemsTests", "test", ["CommonMarkExtTaskListItems", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkExtYAMLFrontMatterTests", "Tests/CommonMarkExtYAMLFrontMatterTests", "test", ["CommonMarkExtYAMLFrontMatter", "CommonMark", "CommonMarkTestUtil"]),
    ("CommonMarkUITests", "Tests/CommonMarkUITests", "test", ["CommonMarkUI", "CommonMark"]),
]

TESTABLES = [t for t in TARGETS if t[2] == "test"]


def uuid(key: str) -> str:
    """确定性 24 位十六进制 UUID"""
    return hashlib.md5(f"commonmark-swift:{key}".encode()).hexdigest()[:24].upper()


PROJECT_UUID = uuid("project")
MAIN_GROUP_UUID = uuid("maingroup")
PRODUCTS_GROUP_UUID = uuid("products")

objects = []  # (uuid, body)


def add(u: str, body: str):
    objects.append((u, body))


def build_settings_framework(name: str, debug: bool) -> str:
    testability = "\n\t\t\t\tENABLE_TESTABILITY = YES;" if debug else ""
    extra_val = EXTRA_SETTINGS.get(name, "")
    extra = "\n\t\t\t\t" + extra_val if extra_val else ""
    return f"""CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEFINES_MODULE = YES;
				DYLIB_COMPATIBILITY_VERSION = 1;
				DYLIB_CURRENT_VERSION = 1;
				DYLIB_INSTALL_NAME_BASE = "@rpath";{testability}
				FRAMEWORK_VERSION = A;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_KEY_NSHumanReadableCopyright = "";
				INSTALL_PATH = "$(LOCAL_LIBRARY_DIR)/Frameworks";
				MACOSX_DEPLOYMENT_TARGET = 13.0;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.commonmarkswift.{name};
				PRODUCT_MODULE_NAME = {name};
				PRODUCT_NAME = "$(TARGET_NAME)";
				SKIP_INSTALL = YES;
				SWIFT_VERSION = 5.0;
				VERSIONING_SYSTEM = apple-generic;{extra}"""


def build_settings_test(name: str, debug: bool) -> str:
    testability = "\n\t\t\t\tENABLE_TESTABILITY = YES;" if debug else ""
    return f"""CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;{testability}
				GENERATE_INFOPLIST_FILE = YES;
				MACOSX_DEPLOYMENT_TARGET = 13.0;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.commonmarkswift.{name};
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_VERSION = 5.0;"""


def build_settings_project(debug: bool) -> str:
    if debug:
        return """ALWAYS_SEARCH_USER_PATHS = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_TESTABILITY = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				IPHONEOS_DEPLOYMENT_TARGET = 16.0;
				LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
				MACOSX_DEPLOYMENT_TARGET = 13.0;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				MTL_FAST_MATH = YES;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = auto;
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator macosx";
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";"""
    return """ALWAYS_SEARCH_USER_PATHS = NO;
			COPY_PHASE_STRIP = NO;
			DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
			ENABLE_NS_ASSERTIONS = NO;
			ENABLE_STRICT_OBJC_MSGSEND = YES;
			ENABLE_USER_SCRIPT_SANDBOXING = YES;
			GCC_C_LANGUAGE_STANDARD = gnu17;
			IPHONEOS_DEPLOYMENT_TARGET = 16.0;
			LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
			MACOSX_DEPLOYMENT_TARGET = 13.0;
			MTL_ENABLE_DEBUG_INFO = NO;
			MTL_FAST_MATH = YES;
			SDKROOT = auto;
			SUPPORTED_PLATFORMS = "iphoneos iphonesimulator macosx";
			SWIFT_COMPILATION_MODE = wholemodule;
			SWIFT_OPTIMIZATION_LEVEL = "-O";"""


for name, srcdir, kind, deps in TARGETS:
    t_uuid = uuid(f"target:{name}")
    g_uuid = uuid(f"group:{name}")
    prod_uuid = uuid(f"product:{name}")
    sources_uuid = uuid(f"phase:sources:{name}")
    frameworks_uuid = uuid(f"phase:frameworks:{name}")
    resources_uuid = uuid(f"phase:resources:{name}")
    cl_uuid = uuid(f"configlist:{name}")
    dbg_uuid = uuid(f"config:debug:{name}")
    rel_uuid = uuid(f"config:release:{name}")

    product_name = f"{name}.framework" if kind == "framework" else f"{name}.xctest"
    product_type = (
        "com.apple.product-type.framework" if kind == "framework" else "com.apple.product-type.bundle.unit-test"
    )

    # 依赖:target dependencies(构建顺序)+ test bundle 的链接条目
    dep_uuids = []
    link_buildfiles = []
    for dep in deps:
        dep_proxy_uuid = uuid(f"depproxy:{name}:{dep}")
        dep_td_uuid = uuid(f"dep:{name}:{dep}")
        ref_proxy_uuid = uuid(f"refproxy:{name}:{dep}")
        ref_proxy_cp_uuid = uuid(f"refproxycp:{name}:{dep}")
        link_bf_uuid = uuid(f"link:{name}:{dep}")
        add(
            dep_proxy_uuid,
            f"""isa = PBXContainerItemProxy;
				containerPortal = {PROJECT_UUID};
				proxyType = 1;
				remoteGlobalIDString = {uuid(f'target:{dep}')};
				remoteInfo = {dep};""",
        )
        add(
            dep_td_uuid,
            f"""isa = PBXTargetDependency;
				target = {uuid(f'target:{dep}')};
				targetProxy = {dep_proxy_uuid};""",
        )
        dep_uuids.append(dep_td_uuid)
        if kind == "test":
            add(
                ref_proxy_cp_uuid,
                f"""isa = PBXContainerItemProxy;
				containerPortal = {PROJECT_UUID};
				proxyType = 2;
				remoteGlobalIDString = {uuid(f'product:{dep}')};
				remoteInfo = {dep};""",
            )
            add(
                ref_proxy_uuid,
                f"""isa = PBXReferenceProxy;
				fileType = wrapper.framework;
				path = {dep}.framework;
				remoteRef = {ref_proxy_cp_uuid};
				sourceTree = BUILT_PRODUCTS_DIR;""",
            )
            add(
                link_bf_uuid,
                f"""isa = PBXBuildFile;
				fileRef = {ref_proxy_uuid};""",
            )
            link_buildfiles.append(link_bf_uuid)

    links_section = "\n".join(f"\t\t\t\t{u}," for u in link_buildfiles)
    phases = f"""isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
{links_section}
			);
			runOnlyForDeploymentPostprocessing = 0;"""
    add(frameworks_uuid, phases)
    add(
        sources_uuid,
        """isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;""",
    )
    add(
        resources_uuid,
        """isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;""",
    )

    # C target(Sources/<name>/include/*.h)需要 public headers + Headers phase,
    # 使拷贝进 framework 的 MODULEMAP_FILE 能按 framework 语义解析相对头文件。
    headers_uuid = None
    inc_dir = os.path.join(ROOT, srcdir, "include")
    if os.path.isdir(inc_dir):
        hdrs = sorted(f for f in os.listdir(inc_dir) if f.endswith(".h"))
        if hdrs:
            hdr_buildfiles = []
            for hf in hdrs:
                ref_u = uuid(f"hdrref:{name}:{hf}")
                add(
                    ref_u,
                    f"""isa = PBXFileReference;
			lastKnownFileType = sourcecode.c.h;
			name = {hf};
			path = {srcdir}/include/{hf};
			sourceTree = SOURCE_ROOT;""",
                )
                bf_u = uuid(f"hdrbf:{name}:{hf}")
                add(
                    bf_u,
                    f"""isa = PBXBuildFile;
			fileRef = {ref_u};
			settings = {{ATTRIBUTES = (Public, );}};""",
                )
                hdr_buildfiles.append(bf_u)
            headers_uuid = uuid(f"headers:{name}")
            hdr_list = "\n".join(f"\t\t\t\t{u}," for u in hdr_buildfiles)
            add(
                headers_uuid,
                f"""isa = PBXHeadersBuildPhase;
			buildActionMask = 2147483647;
			files = (
{hdr_list}
			);
			runOnlyForDeploymentPostprocessing = 0;""",
            )
    add(
        g_uuid,
        f"""isa = PBXFileSystemSynchronizedRootGroup;
			path = {srcdir};
			sourceTree = "<group>";""",
    )
    add(
        prod_uuid,
        f"""isa = PBXFileReference;
			explicitFileType = {"wrapper.cfbundle" if kind == "test" else "wrapper.framework"};
			includeInIndex = 0;
			path = {product_name};
			sourceTree = BUILT_PRODUCTS_DIR;""",
    )
    settings_fn = build_settings_framework if kind == "framework" else build_settings_test
    add(
        dbg_uuid,
        f"""isa = XCBuildConfiguration;
			buildSettings = {{
				{settings_fn(name, True)}
			}};
			name = Debug;""",
    )
    add(
        rel_uuid,
        f"""isa = XCBuildConfiguration;
			buildSettings = {{
				{settings_fn(name, False)}
			}};
			name = Release;""",
    )
    add(
        cl_uuid,
        f"""isa = XCConfigurationList;
			buildConfigurations = (
				{dbg_uuid},
				{rel_uuid},
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;""",
    )
    headers_phase_entry = f"\n\t\t\t\t{headers_uuid}," if headers_uuid else ""
    deps_section = "\n".join(f"\t\t\t\t{u}," for u in dep_uuids)
    add(
        t_uuid,
        f"""isa = PBXNativeTarget;
			buildConfigurationList = {cl_uuid};
			buildPhases = ({headers_phase_entry}
				{sources_uuid},
				{frameworks_uuid},
				{resources_uuid},
			);
			buildRules = (
			);
			dependencies = (
{deps_section}
			);
			fileSystemSynchronizedGroups = (
				{g_uuid},
			);
			name = {name};
			packageProductDependencies = (
			);
			productName = {name};
			productReference = {prod_uuid};
			productType = "{product_type}";""",
    )

# main group / products group / project
synced_children = "\n".join(f"\t\t\t\t{uuid(f'group:{t[0]}')}," for t in TARGETS)
add(
    MAIN_GROUP_UUID,
    f"""isa = PBXGroup;
		children = (
{synced_children}
			{PRODUCTS_GROUP_UUID},
		);
		sourceTree = "<group>";""",
)
product_refs = "\n".join(f"\t\t\t\t{uuid(f'product:{t[0]}')}," for t in TARGETS)
add(
    PRODUCTS_GROUP_UUID,
    f"""isa = PBXGroup;
		children = (
{product_refs}
		);
		name = Products;
		sourceTree = "<group>";""",
)

proj_dbg = uuid("config:debug:project")
proj_rel = uuid("config:release:project")
proj_cl = uuid("configlist:project")
add(
    proj_dbg,
    f"""isa = XCBuildConfiguration;
		buildSettings = {{
			{build_settings_project(True)}
		}};
		name = Debug;""",
)
add(
    proj_rel,
    f"""isa = XCBuildConfiguration;
		buildSettings = {{
			{build_settings_project(False)}
		}};
		name = Release;""",
)
add(
    proj_cl,
    f"""isa = XCConfigurationList;
		buildConfigurations = (
			{proj_dbg},
			{proj_rel},
		);
		defaultConfigurationIsVisible = 0;
		defaultConfigurationName = Release;""",
)

target_list = "\n".join(f"\t\t\t\t{uuid(f'target:{t[0]}')}," for t in TARGETS)
add(
    PROJECT_UUID,
    f"""isa = PBXProject;
		attributes = {{
			BuildIndependentTargetsInParallel = 1;
			LastSwiftUpdateCheck = 2600;
			LastUpgradeCheck = 2600;
		}};
		buildConfigurationList = {proj_cl};
		compatibilityVersion = "Xcode 14.0";
		developmentRegion = en;
		hasScannedForEncodings = 0;
		knownRegions = (
			en,
			Base,
		);
		mainGroup = {MAIN_GROUP_UUID};
		minimizedProjectReferenceProxies = 1;
		preferredProjectObjectVersion = 77;
		productRefGroup = {PRODUCTS_GROUP_UUID};
		projectDirPath = "";
		projectRoot = "";
		targets = (
{target_list}
		);""",
)

body = "\n".join(f"\t\t{u} = {{\n{b}\n\t\t}};" for u, b in objects)
pbxproj = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 70;
	objects = {{
{body}
	}};
	rootObject = {PROJECT_UUID};
}}
"""

os.makedirs(PROJ_DIR, exist_ok=True)
with open(os.path.join(PROJ_DIR, "project.pbxproj"), "w") as f:
    f.write(pbxproj)

# 共享 scheme:CommonMark-All(构建主 framework,跑全部 12 个 test bundles)
testables = "\n".join(
    f"""            <TestableReference
               skipped = "No"
               parallelizable = "No">
               <BuildableReference
                  BuildableIdentifier = "primary"
                  BlueprintIdentifier = "{uuid(f'target:{t[0]}')}"
                  BuildableName = "{t[0]}.xctest"
                  BlueprintName = "{t[0]}"
                  ReferencedContainer = "container:{PROJECT_NAME}.xcodeproj">
               </BuildableReference>
            </TestableReference>"""
    for t in TESTABLES
)

scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2650"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES"
      buildArchitectures = "Automatic">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{uuid('target:CommonMark')}"
               BuildableName = "CommonMark.framework"
               BlueprintName = "CommonMark"
               ReferencedContainer = "container:{PROJECT_NAME}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
{testables}
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""

scheme_dir = os.path.join(PROJ_DIR, "xcshareddata", "xcschemes")
os.makedirs(scheme_dir, exist_ok=True)
with open(os.path.join(scheme_dir, "CommonMark-All.xcscheme"), "w") as f:
    f.write(scheme)

print(f"Generated {PROJ_DIR}")
