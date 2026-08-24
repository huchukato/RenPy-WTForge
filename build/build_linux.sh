#!/usr/bin/env bash
# Crea un pacchetto Linux autocontenuto per Ren'Py WTForge (tar.gz)
# Va eseguito su una macchina Linux con l'ambiente ".venv" già creato
# (es. tramite `uv sync` o avviando `./start.sh` almeno una volta).
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR/.."
cd "$PROJECT_DIR"

if [ ! -d ".venv" ]; then
    echo "[WTForge Linux] ERROR: .venv non trovato. Esegui prima ./start.sh (o 'uv sync') per crearlo."
    exit 1
fi

APP_NAME="RenPy-WTForge"
VERSION=$(grep -E '^version[[:space:]]*=[[:space:]]*"' pyproject.toml | head -1 | sed -E 's/.*"([^"]+)".*/\1/')
ARCH=$(uname -m)
BUNDLE_NAME="${APP_NAME}-v${VERSION}-linux-${ARCH}"
BUNDLE_DIR="dist/${BUNDLE_NAME}"

echo "[WTForge Linux] Building ${BUNDLE_NAME}..."

rm -rf "$BUNDLE_DIR"
mkdir -p "$BUNDLE_DIR"

# Copia il progetto nel bundle
echo "[WTForge Linux] Copying project into bundle..."
cp -R ".venv" "$BUNDLE_DIR/.venv"
cp wt_tool.py wt_analyzer.py wt_generator.py wt_extractor.py wt_effects.py wt_gallery.py "$BUNDLE_DIR/"
cp start.sh start.bat pyproject.toml README.md README_it.md "$BUNDLE_DIR/"
cp -r img "$BUNDLE_DIR/img"
cp -r "UnRen Tools" "$BUNDLE_DIR/UnRen Tools"
mkdir -p "$BUNDLE_DIR/config"

# Script di lancio autocontenuto (usa il python già presente in .venv, senza
# richiedere uv sulla macchina di destinazione)
LAUNCHER="$BUNDLE_DIR/RenPy-WTForge.sh"
cat > "$LAUNCHER" <<'LAUNCHER'
#!/usr/bin/env bash
# Launcher autocontenuto per RenPy-WTForge (Linux)

APP_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$APP_DIR"

PYTHON="$APP_DIR/.venv/bin/python"
if [ ! -x "$PYTHON" ]; then
    echo "[WTForge] ERRORE: virtualenv non trovato in $APP_DIR/.venv"
    read -p "Premi Invio per uscire..."
    exit 1
fi

PYTHON_BASE=$("$PYTHON" -c "import sys; print(sys.base_prefix)")
if [ -d "$PYTHON_BASE/lib/tcl8.6" ]; then
    export TCL_LIBRARY="$PYTHON_BASE/lib/tcl8.6"
fi
if [ -d "$PYTHON_BASE/lib/tk8.6" ]; then
    export TK_LIBRARY="$PYTHON_BASE/lib/tk8.6"
fi

export PYTHONPATH="$APP_DIR"
exec "$PYTHON" wt_tool.py
LAUNCHER

chmod +x "$LAUNCHER"

echo "[WTForge Linux] Bundle ready: $BUNDLE_DIR"

# Crea archivio tar.gz per la distribuzione
ARCHIVE_NAME="${BUNDLE_NAME}.tar.gz"
ARCHIVE_PATH="dist/${ARCHIVE_NAME}"

echo "[WTForge Linux] Creating archive: $ARCHIVE_PATH"
rm -f "$ARCHIVE_PATH"
tar -czf "$ARCHIVE_PATH" -C dist "$BUNDLE_NAME"
echo "[WTForge Linux] Archive ready: $ARCHIVE_PATH"
