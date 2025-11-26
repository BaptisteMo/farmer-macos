# ⚡ Quick Start - Configuration Xcode

## 🎯 Étapes rapides (5 minutes)

### 1️⃣ Ouvrir Xcode

```bash
open "Farmer.xcodeproj"
```

### 2️⃣ Supprimer l'ancien fichier

Dans le navigateur de fichiers Xcode (panneau gauche) :
- Trouver `Dofus_SwitcherApp.swift`
- Clic droit → **Delete** → **Move to Trash**

### 3️⃣ Ajouter les nouveaux fichiers

**A. Ajouter le dossier Backend/** :
1. Clic droit sur le projet "Farmer" → **Add Files to "Farmer"...**
2. Sélectionner le dossier `Backend/`
3. ✅ Cocher "Copy items if needed"
4. ✅ Cocher "Create groups"
5. ✅ Target: Farmer
6. Cliquer **Add**

**B. Ajouter FarmerApp.swift** :
1. Clic droit sur le projet "Farmer" → **Add Files to "Farmer"...**
2. Sélectionner `FarmerApp.swift`
3. ✅ Cocher "Copy items if needed"
4. ✅ Target: Farmer
5. Cliquer **Add**

**C. Ajouter le dossier UI/** :
1. Clic droit sur le projet "Farmer" → **Add Files to "Farmer"...**
2. Sélectionner le dossier `ui/`
3. ⚠️ **Cocher "Create folder references"** (dossier bleu 🔵, PAS jaune 📁)
4. ✅ Target: Farmer
5. Cliquer **Add**

### 4️⃣ Vérifier les fichiers

Votre projet doit maintenant contenir :

```
Farmer/
├── 🔵 ui/                    ← Dossier BLEU (folder reference)
│   ├── index.html
│   └── app.js
├── 📁 Backend/               ← Dossier jaune (group)
│   ├── Models/
│   │   ├── AppEntry.swift
│   │   └── WindowConfig.swift
│   ├── Services/
│   │   ├── WindowScanner.swift
│   │   └── AppCycler.swift
│   ├── Managers/
│   │   ├── Settings.swift
│   │   ├── HotKeyManager.swift
│   │   └── MouseBindingManager.swift
│   ├── Bridge/
│   │   └── WebViewBridge.swift
│   └── Views/
│       └── WebContentView.swift
├── FarmerApp.swift
├── Assets.xcassets/
└── Dofus-Switcher-Info.plist
```

### 5️⃣ Compiler et lancer

1. **Build** : ⌘ + B
2. **Run** : ⌘ + R

---

## ✅ Checklist de Vérification

Avant de compiler, vérifier :

- [ ] `Dofus_SwitcherApp.swift` a été supprimé
- [ ] `FarmerApp.swift` est présent
- [ ] Tous les fichiers dans `Backend/` sont visibles
- [ ] Le dossier `ui/` est **BLEU** (🔵 folder reference)
- [ ] Dans Build Phases → Compile Sources : 10 fichiers Swift
- [ ] Dans Build Phases → Copy Bundle Resources : dossier `ui`

---

## 🐛 Problèmes Courants

### ❌ "No such module 'WebKit'"
**Solution** : Ajouter WebKit.framework
1. Target → Farmer → Build Phases → Link Binary With Libraries
2. Cliquer "+" → Chercher "WebKit" → Add

### ❌ "index.html not found"
**Solution** : Le dossier `ui/` doit être une "folder reference" (bleu)
1. Supprimer le dossier `ui/` du projet
2. Rajouter avec "Create folder references" coché

### ❌ "Cannot find 'Settings' in scope"
**Solution** : Tous les fichiers Swift ne sont pas dans le target
1. Pour chaque fichier dans Backend/ :
   - Sélectionner le fichier
   - Inspector (panneau droit)
   - Cocher "Farmer" dans Target Membership

---

## 🎉 Résultat Attendu

Au lancement, vous devriez voir :
1. ✅ Icône Dofus dans la barre de menu
2. ✅ Fenêtre avec UI web moderne (Tailwind CSS)
3. ✅ Sidebar avec configurations/hotkeys
4. ✅ Liste des fenêtres détectées après "Rafraîchir"
5. ✅ Logs dans la console Xcode :
   ```
   ✅ Loading HTML from: /path/to/ui/index.html
   📨 JS → Swift: refresh
   🔎 [Dofus] pid=...
   ✅ Data sent to JS
   ```

---

## 📞 Besoin d'aide ?

Consultez [RESTRUCTURATION.md](RESTRUCTURATION.md) pour une documentation complète.

---

**C'est tout ! Bonne compilation 🚀**
