#!/bin/bash

# 🚀 Script de build et lancement rapide pour Farmer
# Usage: ./run.sh

set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"

echo "🔨 Compilation de Farmer..."

# Build avec xcodebuild
xcodebuild \
    -project "Farmer.xcodeproj" \
    -scheme "Farmer" \
    -configuration Debug \
    -derivedDataPath "./build" \
    clean build

echo "✅ Compilation réussie !"

# Trouver l'app compilée
APP_PATH="./build/Build/Products/Debug/Farmer.app"

if [ -d "$APP_PATH" ]; then
    echo "🚀 Lancement de Farmer..."
    open "$APP_PATH"
    echo "✨ Farmer lancé avec succès !"
else
    echo "❌ Erreur: Impossible de trouver l'app compilée"
    echo "Cherché dans: $APP_PATH"
    exit 1
fi
