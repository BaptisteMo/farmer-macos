#!/usr/bin/env python3
"""
Script to verify that all Swift files are properly added to the Xcode target
"""
import os
import re
import plistlib
from pathlib import Path

project_root = Path(__file__).parent
project_file = project_root / "Farmer.xcodeproj" / "project.pbxproj"

# Find all Swift files in the project (excluding build folders)
swift_files = []
for swift_file in project_root.rglob("*.swift"):
    if "build" not in str(swift_file) and ".build" not in str(swift_file):
        swift_files.append(swift_file.relative_to(project_root))

print(f"🔍 Found {len(swift_files)} Swift files:")
for f in sorted(swift_files):
    print(f"  - {f}")

# Read the project.pbxproj file
with open(project_file, 'r') as f:
    pbxproj_content = f.read()

# Find all PBXFileReference entries for Swift files
file_refs = re.findall(r'([A-F0-9]+) /\* (.+?\.swift)', pbxproj_content)
print(f"\n📄 Found {len(file_refs)} Swift file references in project.pbxproj")

# Find all PBXBuildFile entries (files in build phases)
build_files = re.findall(r'([A-F0-9]+) /\* (.+?\.swift) in Sources \*/', pbxproj_content)
print(f"\n🔨 Found {len(build_files)} Swift files in Sources build phase")

# Check which files are missing from build phase
file_ref_names = {name for _, name in file_refs}
build_file_names = {name for _, name in build_files}

missing_from_build = file_ref_names - build_file_names
if missing_from_build:
    print(f"\n⚠️  Files NOT in Sources build phase:")
    for name in sorted(missing_from_build):
        print(f"  ❌ {name}")
else:
    print(f"\n✅ All Swift files are in the Sources build phase")

# Check for files in filesystem but not in project
swift_basenames = {f.name for f in swift_files}
if "GeneratedAssetSymbols.swift" in swift_basenames:
    swift_basenames.remove("GeneratedAssetSymbols.swift")  # Exclude generated file

missing_from_project = swift_basenames - file_ref_names
if missing_from_project:
    print(f"\n⚠️  Files in filesystem but NOT in project:")
    for name in sorted(missing_from_project):
        print(f"  ❌ {name}")
else:
    print(f"\n✅ All Swift files are referenced in project")

print("\n" + "="*60)
if missing_from_build or missing_from_project:
    print("❌ Project configuration issues detected!")
    print("\n💡 Solution: Manually add missing files to Xcode target:")
    print("   1. Open Xcode")
    print("   2. Select each missing file in Project Navigator")
    print("   3. Check 'Target Membership' in File Inspector (right panel)")
    print("   4. Ensure 'Farmer' target is checked")
else:
    print("✅ Project configuration looks good!")
    print("\n💡 If you still see errors, try:")
    print("   1. Product → Clean Build Folder (⇧⌘K)")
    print("   2. Close and reopen Xcode")
    print("   3. Delete ~/Library/Developer/Xcode/DerivedData")
