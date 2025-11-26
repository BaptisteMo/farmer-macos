#!/bin/bash

# Watch Hot Reload pour l'app Farmer
# Surveille les changements de style.css et index.html et copie automatiquement dans le bundle

echo "👀 Watching style.css & index.html for changes..."
echo "🔥 Hot reload activé pour Farmer.app"
echo ""

cd "$(dirname "$0")"

# Vérifie si fswatch est installé
if ! command -v fswatch &> /dev/null; then
    echo "❌ fswatch n'est pas installé"
    echo "📦 Installe-le avec: brew install fswatch"
    exit 1
fi

# Chemin vers le bundle de l'app
APP_BUNDLE="../build/Build/Products/Debug/Farmer.app/Contents/Resources"

# Watch les fichiers CSS et HTML et copie-les dans le bundle
fswatch style.css index.html | while read CHANGED_FILE; do
    BASENAME=$(basename "$CHANGED_FILE")

    echo "🔄 $(date '+%H:%M:%S') - $BASENAME modifié, copie dans le bundle..."

    # Copie le fichier dans le bundle (le script JS rechargera automatiquement)
    if [ -d "$APP_BUNDLE" ]; then
        cp "$CHANGED_FILE" "$APP_BUNDLE/$BASENAME"
        echo "✅ $BASENAME copié - l'app se rechargera automatiquement"
    else
        echo "⚠️  Bundle introuvable: $APP_BUNDLE"
        echo "   Lance d'abord l'app avec ./run.sh"
    fi
done
