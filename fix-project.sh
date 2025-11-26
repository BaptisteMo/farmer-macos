#!/bin/bash

# Script pour nettoyer et réparer le projet Xcode
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"

echo "🧹 Nettoyage du projet..."

# 1. Supprimer les fichiers de build
rm -rf build/
rm -rf DerivedData/

# 2. Supprimer les fichiers dupliqués
rm -f "FarmerApp 2.swift"

# 3. Nettoyer le cache Xcode
xcodebuild clean \
    -project "Farmer.xcodeproj" \
    -scheme "Farmer" \
    -configuration Debug

echo "✅ Projet nettoyé !"
echo ""
echo "⚠️  IMPORTANT: Ouvrez maintenant Xcode et:"
echo "   1. Recherchez 'FarmerApp 2.swift' dans le navigateur de fichiers"
echo "   2. Si présent, supprimez-le (clic droit → Delete → Remove Reference)"
echo "   3. Vérifiez que seul 'FarmerApp.swift' est présent"
echo ""
echo "Puis relancez: ./run.sh"
