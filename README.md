# ForensicClean

Windows forensic traces cleanup tool. Selectively removes traces that may have been collected (e.g. by ForensicCollect.ps1), without compromising system stability.

---

## English

### Requirements

- Windows (run as **Administrator**)
- PowerShell

### Usage

1. **Close all applications** before running (browsers, Explorer windows, Office, etc.). This reduces locked-file errors and ensures a more complete cleanup.
2. Double-click `Launcher.bat` or run it from an elevated command prompt.
3. By default, the script performs **real** cleanup. To preview only (no changes):  
   `Launcher.bat --simulation`

### What it cleans

- PowerShell history
- Prefetch
- Recent files (JumpLists, AutomaticDestinations, etc.)
- ThumbCache / IconCache
- Temp folders
- DNS cache
- MRU OpenSave, MUICache, AppCompatFlags, ShellBags, UserAssist, TypedPaths, SessionState, WordWheelQuery, RunMRU
- Recycle Bin (all drives)
- Event logs (Application, Security, System)

### Files

- `ForensicClean.ps1` — main cleanup script
- `Launcher.bat` — runs the script with admin elevation and UTF-8 console

---

## Français

### Prérequis

- Windows (exécution en tant qu’**Administrateur**)
- PowerShell

### Utilisation

1. **Fermez tous les logiciels** avant de lancer (navigateurs, fenêtres de l’Explorateur, Office, etc.). Cela limite les erreurs de fichiers verrouillés et permet un nettoyage plus complet.
2. Double-cliquez sur `Launcher.bat` ou exécutez-le depuis une invite de commandes élevée.
3. Par défaut, le script effectue un nettoyage **réel**. Pour simuler sans rien modifier :  
   `Launcher.bat --simulation`

### Ce qui est nettoyé

- Historique PowerShell
- Prefetch
- Fichiers récents (JumpLists, AutomaticDestinations, etc.)
- ThumbCache / IconCache
- Dossiers temporaires
- Cache DNS
- MRU OpenSave, MUICache, AppCompatFlags, ShellBags, UserAssist, TypedPaths, SessionState, WordWheelQuery, RunMRU
- Corbeille (tous les lecteurs)
- Journaux d’événements (Application, Sécurité, Système)

### Fichiers

- `ForensicClean.ps1` — script principal de nettoyage
- `Launcher.bat` — lance le script avec élévation admin et console en UTF-8
