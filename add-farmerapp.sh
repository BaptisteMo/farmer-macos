#!/bin/bash

# Script pour ajouter FarmerApp.swift au projet Xcode via xcodebuild
set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"

echo "📦 Ajout de FarmerApp.swift au projet Xcode..."

# La solution la plus simple est d'ouvrir Xcode et demander à l'utilisateur de le faire
echo ""
echo "⚠️  ACTION REQUISE:"
echo ""
echo "Ouvrez Xcode et suivez ces étapes:"
echo ""
echo "1. Ouvrir le projet:"
echo "   open Farmer.xcodeproj"
echo ""
echo "2. Dans le navigateur de fichiers (panneau gauche):"
echo "   - Clic droit sur le dossier principal 'Farmer'"
echo "   - Sélectionner 'Add Files to \"Farmer\"...'"
echo ""
echo "3. Sélectionner le fichier:"
echo "   - Naviguer vers: $(pwd)"
echo "   - Sélectionner: FarmerApp.swift"
echo "   - ✅ Cocher 'Copy items if needed'"
echo "   - ✅ Cocher 'Farmer' dans Targets"
echo "   - Cliquer 'Add'"
echo ""
echo "4. Fermer Xcode"
echo ""
echo "5. Relancer: ./run.sh"
echo ""

# Ouvrir Xcode automatiquement
read -p "Voulez-vous ouvrir Xcode maintenant ? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    open "Farmer.xcodeproj"
fi
