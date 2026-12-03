#!/usr/bin/env bash
set -euo pipefail

REPO="mediatar/touchclip"
INSTALL_DIR="/Applications"
TARGET_APP="$INSTALL_DIR/TouchClip.app"

MODE="auto"
for arg in "$@"; do
    case "$arg" in
        --from-source) MODE="source" ;;
        --release) MODE="release" ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: install.sh [--from-source | --release]" >&2
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd || true)"

if [[ "$MODE" == "auto" ]]; then
    if [[ -n "$REPO_ROOT" && -f "$REPO_ROOT/Package.swift" && -f "$REPO_ROOT/scripts/build-app.sh" ]]; then
        MODE="source"
    else
        MODE="release"
    fi
fi

TMP_DIR=""
cleanup() {
    if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT

SOURCE_APP=""
if [[ "$MODE" == "source" ]]; then
    echo "Сборка TouchClip из исходников..."
    cd "$REPO_ROOT"
    ./scripts/build-app.sh
    SOURCE_APP="$REPO_ROOT/build/TouchClip.app"
else
    echo "Загрузка последнего релиза TouchClip из GitHub ($REPO)..."
    TMP_DIR="$(mktemp -d)"
    ARCH="$(uname -m)"
    ASSET_URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" \
        | python3 -c '
import json, sys
data = json.load(sys.stdin)
arch = sys.argv[1]
assets = data.get("assets", [])
zips = [a["browser_download_url"] for a in assets if a["name"].endswith(".zip")]
preferred = [u for u in zips if arch in u] or zips
if not preferred:
    sys.exit(1)
print(preferred[0])
' "$ARCH")"

    if [[ -z "$ASSET_URL" ]]; then
        echo "Не найден .zip-архив релиза на GitHub." >&2
        exit 1
    fi

    ZIP_FILE="$TMP_DIR/TouchClip.zip"
    curl -fsSL "$ASSET_URL" -o "$ZIP_FILE"
    ditto -x -k "$ZIP_FILE" "$TMP_DIR/extracted"
    SOURCE_APP="$TMP_DIR/extracted/TouchClip.app"
fi

if [[ ! -d "$SOURCE_APP" ]]; then
    echo "Ошибка: TouchClip.app не найден по пути $SOURCE_APP" >&2
    exit 1
fi

pkill -x TouchClip >/dev/null 2>&1 || true
sleep 0.4

echo "Установка в $TARGET_APP..."
rm -rf "$TARGET_APP"
cp -R "$SOURCE_APP" "$TARGET_APP"

xattr -dr com.apple.quarantine "$TARGET_APP" >/dev/null 2>&1 || true

echo "Запуск TouchClip..."
open "$TARGET_APP"

echo ""
echo "TouchClip установлен в $TARGET_APP."
echo "Если окно настроек запросит доступ «Универсальный доступ» (Accessibility),"
echo "включите TouchClip в Системных настройках -> Конфиденциальность и безопасность."
