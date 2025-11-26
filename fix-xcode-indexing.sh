#!/bin/bash
set -e

echo "🧹 Fixing Xcode Indexing Issues"
echo "================================"
echo ""

# 1. Kill Xcode and related processes
echo "1️⃣  Killing Xcode and SourceKit processes..."
killall Xcode 2>/dev/null || true
killall SourceKitService 2>/dev/null || true
killall sourcekit-lsp 2>/dev/null || true
killall ibtoold 2>/dev/null || true
sleep 2
echo "   ✅ Processes killed"

# 2. Clean DerivedData
echo ""
echo "2️⃣  Cleaning DerivedData..."
rm -rf ~/Library/Developer/Xcode/DerivedData/Farmer-*
rm -rf ~/Library/Developer/Xcode/DerivedData/*
echo "   ✅ DerivedData cleaned"

# 3. Clean Module Cache
echo ""
echo "3️⃣  Cleaning Module Cache..."
rm -rf ~/Library/Caches/org.swift.swiftpm
rm -rf ~/Library/Caches/com.apple.dt.Xcode
rm -rf ~/Library/Developer/Xcode/DerivedData/ModuleCache.noindex
rm -rf ~/Library/Developer/CoreSimulator/Caches
echo "   ✅ Module cache cleaned"

# 4. Clean project build folder
echo ""
echo "4️⃣  Cleaning project build folder..."
cd "/Users/morillonbaptiste/Dofus Switcher"
rm -rf build
rm -rf .build
echo "   ✅ Project build folder cleaned"

# 5. Clean Xcode workspace data
echo ""
echo "5️⃣  Cleaning workspace data..."
rm -rf Farmer.xcodeproj/project.xcworkspace/xcuserdata
rm -rf Farmer.xcodeproj/xcuserdata/*/xcschemes
echo "   ✅ Workspace data cleaned"

# 6. Build the project to regenerate indexes
echo ""
echo "6️⃣  Rebuilding project to regenerate indexes..."
xcodebuild -project Farmer.xcodeproj -scheme Farmer -configuration Debug clean build \
    2>&1 | grep -E "(BUILD|error:|warning:)" || true
echo "   ✅ Project rebuilt"

echo ""
echo "================================"
echo "✅ Done! Now:"
echo "   1. Open Xcode"
echo "   2. Wait for indexing to complete (top bar)"
echo "   3. If errors persist, press ⇧⌘K (Product → Clean Build Folder)"
echo "   4. Then ⌘B (Product → Build)"
echo ""
