#!/bin/bash

# Configuration
APP_NAME="Farmer"
VERSION="1.0"
BUILD_MODE="Release"
OUTPUT_DMG="dist/${APP_NAME}_${VERSION}.dmg"
SOURCE_APP="build/Build/Products/${BUILD_MODE}/${APP_NAME}.app"
TEMP_DIR="temp_dmg"
BUNDLE_ID="Test.Dofus-Switcher"

# Couleurs pour les messages
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "📦 Création du DMG pour ${APP_NAME} v${VERSION}"

# Étape 1: Nettoyer les UserDefaults pour un build propre
echo -e "${YELLOW}🧹 Nettoyage des données de test...${NC}"
PREFS_FILE="$HOME/Library/Preferences/${BUNDLE_ID}.plist"
if [ -f "$PREFS_FILE" ]; then
    BACKUP_FILE="$HOME/Library/Preferences/${BUNDLE_ID}.backup.plist"
    echo "   💾 Sauvegarde des préférences actuelles -> ${BUNDLE_ID}.backup.plist"
    cp "$PREFS_FILE" "$BACKUP_FILE"
    echo "   🗑️  Suppression de: $PREFS_FILE"
    rm "$PREFS_FILE"
else
    echo "   ✅ Aucune donnée à nettoyer"
fi

# Nettoyer les containers (si sandbox était activé avant)
CONTAINER_DIR="$HOME/Library/Containers/${BUNDLE_ID}"
if [ -d "$CONTAINER_DIR" ]; then
    echo "   🗑️  Nettoyage du container: $CONTAINER_DIR"
    rm -rf "$CONTAINER_DIR"
fi

# Étape 2: Build en mode Release
echo -e "${YELLOW}🔨 Build de l'application en mode ${BUILD_MODE}...${NC}"
xcodebuild -project "Farmer.xcodeproj" \
           -scheme "Farmer" \
           -configuration ${BUILD_MODE} \
           -derivedDataPath build \
           clean build \
           CODE_SIGN_IDENTITY="-" \
           CODE_SIGNING_REQUIRED=NO \
           CODE_SIGNING_ALLOWED=NO \
           > /dev/null 2>&1

if [ $? -ne 0 ]; then
    echo -e "${RED}❌ Erreur lors du build${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Build réussi${NC}"

# Vérifier que l'app existe
if [ ! -d "$SOURCE_APP" ]; then
    echo -e "${RED}❌ L'application n'existe pas: $SOURCE_APP${NC}"
    exit 1
fi

# Créer le répertoire de destination
mkdir -p dist

# Supprimer l'ancien DMG s'il existe
if [ -f "$OUTPUT_DMG" ]; then
    echo "🗑️  Suppression de l'ancien DMG..."
    rm "$OUTPUT_DMG"
fi

# Créer un répertoire temporaire pour le DMG
echo "📁 Préparation des fichiers..."
rm -rf "$TEMP_DIR"
mkdir -p "$TEMP_DIR"

# Copier l'application
cp -R "$SOURCE_APP" "$TEMP_DIR/"

# Extraire l'icône de l'app pour le volume
VOLUME_ICON="$SOURCE_APP/Contents/Resources/AppIcon.icns"

# Créer le DMG
echo "🎨 Création du DMG..."

if [ -f "$VOLUME_ICON" ]; then
    # Avec l'icône du volume
    create-dmg \
      --volname "$APP_NAME" \
      --volicon "$VOLUME_ICON" \
      --window-pos 200 120 \
      --window-size 600 400 \
      --icon-size 100 \
      --icon "${APP_NAME}.app" 175 190 \
      --hide-extension "${APP_NAME}.app" \
      --app-drop-link 425 190 \
      "$OUTPUT_DMG" \
      "$TEMP_DIR"
else
    # Sans l'icône du volume
    create-dmg \
      --volname "$APP_NAME" \
      --window-pos 200 120 \
      --window-size 600 400 \
      --icon-size 100 \
      --icon "${APP_NAME}.app" 175 190 \
      --hide-extension "${APP_NAME}.app" \
      --app-drop-link 425 190 \
      "$OUTPUT_DMG" \
      "$TEMP_DIR"
fi

# Nettoyer
echo "🧹 Nettoyage du dossier temporaire..."
rm -rf "$TEMP_DIR"

# Restaurer les préférences de l'utilisateur
BACKUP_FILE="$HOME/Library/Preferences/${BUNDLE_ID}.backup.plist"
if [ -f "$BACKUP_FILE" ]; then
    echo -e "${YELLOW}♻️  Restauration de vos préférences...${NC}"
    mv "$BACKUP_FILE" "$PREFS_FILE"
    echo "   ✅ Préférences restaurées"
fi

if [ -f "$OUTPUT_DMG" ]; then
    echo ""
    echo -e "${GREEN}╔════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║  ✅ DMG créé avec succès !                                ║${NC}"
    echo -e "${GREEN}╚════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "📦 Fichier: $OUTPUT_DMG"
    echo "📊 Taille: $(du -h "$OUTPUT_DMG" | cut -f1)"
    echo "🔧 Mode: ${BUILD_MODE}"
    echo ""
    echo -e "${GREEN}✨ Ce DMG contient une installation propre, sans données de test${NC}"
    echo ""
else
    echo -e "${RED}❌ Erreur lors de la création du DMG${NC}"
    exit 1
fi
