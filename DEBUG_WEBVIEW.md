# 🐛 Guide de Débogage WKWebView

## Symptôme : Carré Gris

Si vous voyez un carré gris au lieu de l'UI web, suivez ces étapes :

### 1️⃣ Vérifier les Fichiers dans le Bundle

```bash
cd "/Users/morillonbaptiste/Dofus Switcher"
ls -la "build/Build/Products/Debug/Farmer.app/Contents/Resources/"
```

**Attendu** :
```
app.js
index.html
```

### 2️⃣ Vérifier les Logs de l'App

Ouvrir **Console.app** (dans Applications/Utilitaires/) :
1. Chercher "Farmer" dans la barre de recherche
2. Lancer l'app `./run.sh`
3. Observer les messages qui commencent par ✅ ou ❌

**Messages attendus** :
```
✅ Loading HTML from: /path/to/Farmer.app/Contents/Resources/index.html
✅ WKWebView: Page loaded successfully
```

### 3️⃣ Inspecter le WebView

1. Ouvrir Safari
2. Menu Safari → Preferences → Advanced
3. Cocher "Show Develop menu in menu bar"
4. Lancer Farmer
5. Menu Develop → [Votre Mac] → Farmer → index.html
6. La console JavaScript s'ouvre → vérifier les erreurs

### 4️⃣ Test avec Page Minimale

Si rien ne fonctionne, testez avec une page HTML minimale :

```html
<!DOCTYPE html>
<html>
<body style="background: red; color: white;">
    <h1>TEST</h1>
</body>
</html>
```

Sauvegarder dans `ui/test.html` et modifier WebContentView pour charger "test" au lieu de "index".

### 5️⃣ Permissions macOS

Vérifier que l'app a les permissions nécessaires :
- System Preferences → Security & Privacy → Privacy
- Vérifier : **Accessibility**, **Input Monitoring**

### 6️⃣ Problèmes Courants

| Symptôme | Cause | Solution |
|----------|-------|----------|
| Carré gris | HTML ne se charge pas | Vérifier le chemin dans WebContentView |
| Carré blanc | HTML chargé mais CSS ne fonctionne pas | Vérifier les chemins relatifs dans index.html |
| Contenu visible mais pas d'interaction | JavaScript ne fonctionne pas | Inspecter la console JavaScript (Safari) |
| Erreur "File not found" | Fichiers pas dans le bundle | Vérifier Copy Bundle Resources dans Xcode |

### 7️⃣ Activer Plus de Logs

Modifier `WebContentView.swift` pour ajouter :

```swift
class Coordinator: NSObject, WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        print("✅ WKWebView: Page loaded")
        webView.evaluateJavaScript("document.body.innerHTML") { result, error in
            if let html = result as? String {
                print("📄 HTML Content (first 200 chars): \(String(html.prefix(200)))")
            }
            if let error = error {
                print("❌ Error reading HTML: \(error)")
            }
        }
    }
}
```

---

## 🚀 Solution Rapide

Si vous êtes bloqué, utilisez cette version simplifiée de `WebContentView.swift` :

```swift
private func loadHTML(in webView: WKWebView) {
    // Charger directement une page HTML simple
    let html = """
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="UTF-8">
        <style>
            body {
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                color: white;
                font-family: -apple-system;
                display: flex;
                align-items: center;
                justify-content: center;
                height: 100vh;
                margin: 0;
            }
        </style>
    </head>
    <body>
        <h1>✅ WKWebView fonctionne !</h1>
    </body>
    </html>
    """

    webView.loadHTMLString(html, baseURL: nil)
    print("✅ Loading inline HTML")
}
```

Si cela fonctionne, le problème vient du chargement du fichier externe.

---

**Besoin d'aide ?** Consultez les logs dans Console.app ou contactez-moi ! 😊
