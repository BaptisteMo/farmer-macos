#!/bin/bash

# Script de build et lancement pour Farmer
# Usage: ./build.sh [clean|run|release]

set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_NAME="Farmer"
SCHEME="Farmer"

cd "$PROJECT_DIR"

case "${1:-build}" in
    clean)
        echo "🧹 Nettoyage du projet..."
        xcodebuild clean \
            -project "${PROJECT_NAME}.xcodeproj" \
            -scheme "$SCHEME" \
            -configuration Debug
        rm -rf build/
        echo "✅ Nettoyage terminé"
        ;;

    build)
        echo "🔨 Compilation du projet..."
        xcodebuild build \
            -project "${PROJECT_NAME}.xcodeproj" \
            -scheme "$SCHEME" \
            -configuration Debug \
            -derivedDataPath build/
        echo "✅ Compilation terminée"
        echo "📦 App disponible : build/Build/Products/Debug/${PROJECT_NAME}.app"
        ;;

    run)
        echo "🔨 Compilation..."
        xcodebuild build \
            -project "${PROJECT_NAME}.xcodeproj" \
            -scheme "$SCHEME" \
            -configuration Debug \
            -derivedDataPath build/

        echo "🚀 Lancement de l'app..."
        open "build/Build/Products/Debug/${PROJECT_NAME}.app"
        ;;

    release)
        echo "🔨 Compilation en mode Release..."
        xcodebuild build \
            -project "${PROJECT_NAME}.xcodeproj" \
            -scheme "$SCHEME" \
            -configuration Release \
            -derivedDataPath build/
        echo "✅ Compilation Release terminée"
        echo "📦 App disponible : build/Build/Products/Release/${PROJECT_NAME}.app"
        ;;

    *)
        echo "Usage: $0 {build|run|clean|release}"
        echo ""
        echo "  build   - Compile l'app (Debug)"
        echo "  run     - Compile et lance l'app"
        echo "  clean   - Nettoie le projet"
        echo "  release - Compile en mode Release"
        exit 1
        ;;
esac
