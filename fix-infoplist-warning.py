#!/usr/bin/env python3
"""
Fix the warning: "Copy Bundle Resources build phase contains this target's Info.plist file"
by removing the Info.plist from the Copy Bundle Resources phase.
"""
import re
from pathlib import Path

project_file = Path("/Users/morillonbaptiste/Dofus Switcher/Farmer.xcodeproj/project.pbxproj")

print("🔧 Fixing Info.plist Copy Bundle Resources warning...")
print(f"   Project file: {project_file}")

# Read the project file
with open(project_file, 'r') as f:
    content = f.read()

# Backup the original file
backup_file = project_file.with_suffix('.pbxproj.backup')
with open(backup_file, 'w') as f:
    f.write(content)
print(f"   ✅ Backup created: {backup_file}")

# Find the PBXFileReference for Info.plist
infoplist_ref_match = re.search(r'([A-F0-9]+) /\* Dofus-Switcher-Info\.plist \*/', content)
if not infoplist_ref_match:
    print("   ⚠️  Could not find Info.plist file reference")
    exit(1)

infoplist_ref_id = infoplist_ref_match.group(1)
print(f"   📄 Found Info.plist reference: {infoplist_ref_id}")

# Find PBXBuildFile entries that reference this Info.plist
build_file_pattern = rf'([A-F0-9]+) /\* Dofus-Switcher-Info\.plist in (?:Resources|Sources) \*/ = \{{isa = PBXBuildFile; fileRef = {infoplist_ref_id}'
matches = list(re.finditer(build_file_pattern, content))

if not matches:
    print("   ✅ Info.plist is not in any build phase (already fixed)")
    exit(0)

print(f"   🔍 Found {len(matches)} build file entries to remove")

# For each match, find the entire PBXBuildFile block and the reference in PBXResourcesBuildPhase
removed_count = 0
for match in matches:
    build_file_id = match.group(1)
    print(f"   🗑️  Removing build file: {build_file_id}")

    # Remove the PBXBuildFile entry
    build_file_block_pattern = rf'{build_file_id} /\* Dofus-Switcher-Info\.plist in (?:Resources|Sources) \*/ = \{{[^}}]*?\}};'
    content = re.sub(build_file_block_pattern, '', content, flags=re.DOTALL)

    # Remove the reference from PBXResourcesBuildPhase or PBXSourcesBuildPhase
    build_phase_ref_pattern = rf'\s*{build_file_id} /\* Dofus-Switcher-Info\.plist in (?:Resources|Sources) \*/,?\n'
    content = re.sub(build_phase_ref_pattern, '', content)

    removed_count += 1

# Clean up any double commas or trailing commas that might have been left
content = re.sub(r',\s*,', ',', content)
content = re.sub(r',(\s*\n\s*\))', r'\1', content)

# Write the modified content back
with open(project_file, 'w') as f:
    f.write(content)

print(f"   ✅ Removed {removed_count} build file entries")
print(f"   ✅ Project file updated")
print("\n✅ Done! The warning should be gone now.")
print("   Please open Xcode and verify the warning is gone.")
