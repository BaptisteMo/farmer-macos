# 🎯 Guide Manuel - Configuration Xcode (5 minutes)

## ⚡ Étapes Simples

### 1️⃣ Ouvrir le projet
```bash
open "Farmer.xcodeproj"
```

### 2️⃣ Supprimer l'ancien fichier
Dans le navigateur de fichiers (panneau gauche) :
- Chercher `Dofus_SwitcherApp.swift`
- Clic droit → **Delete** → **Move to Trash**

### 3️⃣ Ajouter FarmerApp.swift
- Clic droit sur le dossier principal "Farmer" (en haut)
- **Add Files to "Farmer"...**
- Sélectionner `FarmerApp.swift`
- ✅ Cocher **"Copy items if needed"**
- ✅ Cocher **"Farmer"** dans Targets
- Cliquer **Add**

### 4️⃣ Ajouter le dossier Backend/
- Clic droit sur "Farmer"
- **Add Files to "Farmer"...**
- Sélectionner le dossier **Backend/**
- ✅ Cocher **"Create groups"** (dossier jaune 📁)
- ✅ Cocher **"Farmer"** dans Targets
- Cliquer **Add**

### 5️⃣ Ajouter le dossier ui/
- Clic droit sur "Farmer"
- **Add Files to "Farmer"...**
- Sélectionner le dossier **ui/**
- ⚠️ **IMPORTANT** : Cocher **"Create folder references"** (dossier bleu 🔵)
- ✅ Cocher **"Farmer"** dans Targets
- Cliquer **Add**

### 6️⃣ Vérifier Build Phases
- Sélectionner le projet "Farmer" en haut
- Sélectionner le target "Farmer"
- Onglet **Build Phases**

**Compile Sources** doit contenir :
```
✅ FarmerApp.swift
✅ Backend/Models/AppEntry.swift
✅ Backend/Models/WindowConfig.swift
✅ Backend/Services/WindowScanner.swift
✅ Backend/Services/AppCycler.swift
✅ Backend/Managers/Settings.swift
✅ Backend/Managers/HotKeyManager.swift
✅ Backend/Managers/MouseBindingManager.swift
✅ Backend/Bridge/WebViewBridge.swift
✅ Backend/Views/WebContentView.swift
```

**Copy Bundle Resources** doit contenir :
```
✅ Assets.xcassets
✅ ui (dossier bleu 🔵)
```

### 7️⃣ Retirer l'Info.plist des ressources
- Dans **Build Phases** → **Copy Bundle Resources**
- Trouver `Dofus-Switcher-Info.plist`
- Sélectionner et appuyer sur **Delete** (touche Suppr)
- ⚠️ Ceci retire juste du Copy Bundle Resources, pas du projet

### 8️⃣ Compiler
- Fermer Xcode
- Dans le terminal :
```bash
cd "/Users/morillonbaptiste/Dofus Switcher"
./run.sh
```

---

## 🎉 Résultat Attendu

Si tout est correct, vous verrez :
```
🔨 Compilation de Farmer...
✅ Compilation réussie !
🚀 Lancement de Farmer...
✨ Farmer lancé avec succès !
```

Et l'app devrait s'ouvrir avec :
- ✅ Icône Dofus dans la barre de menu
- ✅ Fenêtre avec UI web moderne
- ✅ Sidebar avec configurations/hotkeys
- ✅ Bouton "Rafraîchir la liste"

---

## 🐛 Problèmes Courants

### "Undefined symbols: _main"
→ FarmerApp.swift n'est pas dans "Compile Sources"
→ Recommencer l'étape 3

### "index.html not found"
→ Le dossier ui/ n'est pas une "folder reference" (bleu 🔵)
→ Supprimer ui/ et recommencer l'étape 5

### "Cannot find 'Settings' in scope"
→ Les fichiers Backend/ ne sont pas dans "Compile Sources"
→ Sélectionner chaque fichier → Inspector → Cocher "Farmer" dans Target Membership

---

## ⏱️ Temps Estimé
**5 minutes** si vous suivez les étapes dans l'ordre.

Bonne chance ! 🚀
