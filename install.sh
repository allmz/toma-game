#!/usr/bin/env bash
set -euo pipefail

repo_archive='https://codeload.github.com/allmz/toma-game/tar.gz/refs/heads/main'
godot_version='4.7.2-stable'
install_dir="${TOMA_INSTALL_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/toma-game}"
install_only=false
if [[ ${1-} == --install-only ]]; then
    install_only=true
    shift
fi

case "$(uname -s):$(uname -m)" in
    Darwin:arm64|Darwin:x86_64)
        platform='macos.universal'
        executable='Godot.app/Contents/MacOS/Godot'
        ;;
    Linux:x86_64)
        platform='linux.x86_64'
        executable="Godot_v$godot_version"_linux.x86_64
        ;;
    Linux:aarch64|Linux:arm64)
        platform='linux.arm64'
        executable="Godot_v$godot_version"_linux.arm64
        ;;
    *)
        printf 'Установщик поддерживает macOS и Linux на x86_64 и ARM64.\n' >&2
        exit 1
        ;;
esac

for command in curl tar unzip; do
    if ! command -v "$command" >/dev/null; then
        printf 'Для установки нужна команда %s.\n' "$command" >&2
        exit 1
    fi
done

mkdir -p "$install_dir/engine" "$install_dir/versions"
install_dir=$(cd "$install_dir" && pwd -P)
stage=$(mktemp -d "$install_dir/stage.XXXXXXXX")
cleanup() {
    rm -rf -- "$stage"
}
trap cleanup EXIT

download() {
    curl --fail --location --retry 2 --silent --show-error "$1" --output "$2"
}

runtime_dir="$install_dir/engine/$godot_version-$platform"
engine="$runtime_dir/$executable"
if [[ ! -x "$engine" ]]; then
    printf 'Загружаю Godot %s...\n' "$godot_version"
    mkdir "$stage/engine"
    download "https://github.com/godotengine/godot-builds/releases/download/$godot_version/Godot_v${godot_version}_$platform.zip" "$stage/engine.zip"
    unzip -q "$stage/engine.zip" -d "$stage/engine"
    chmod +x "$stage/engine/$executable"
    mv "$stage/engine" "$runtime_dir"
fi

printf 'Загружаю игру...\n'
download "$repo_archive" "$stage/game.tgz"
if command -v shasum >/dev/null; then
    version=$(shasum -a 256 "$stage/game.tgz" | cut -c1-64)
else
    version=$(sha256sum "$stage/game.tgz" | cut -c1-64)
fi
game_dir="$install_dir/versions/$version"
if [[ ! -f "$game_dir/.toma-installed" ]]; then
    mkdir "$stage/project"
    tar -xzf "$stage/game.tgz" --strip-components=1 -C "$stage/project"
    test -f "$stage/project/project.godot"
    printf 'Импортирую модели, текстуры и звук...\n'
    if ! "$engine" --headless --path "$stage/project" --import >"$install_dir/import.log" 2>&1; then
        printf 'Godot не завершил импорт. Журнал: %s\n' "$install_dir/import.log" >&2
        exit 1
    fi
    touch "$stage/project/.toma-installed"
    mv "$stage/project" "$game_dir"
fi

printf '%s\n' "$game_dir" >"$stage/current"
mv -f "$stage/current" "$install_dir/current"
cat >"$stage/toma" <<'LAUNCH'
#!/usr/bin/env bash
set -euo pipefail
install_dir=$(cd "$(dirname "$0")" && pwd -P)
game_dir=$(cat "$install_dir/current")
engine=$(cat "$install_dir/runtime")
exec "$engine" --path "$game_dir" "$@"
LAUNCH
chmod +x "$stage/toma"
printf '%s\n' "$engine" >"$stage/runtime"
mv -f "$stage/runtime" "$install_dir/runtime"
mv -f "$stage/toma" "$install_dir/toma"
if [[ "$platform" == macos.* ]]; then
    /bin/bash "$game_dir/tools/install_macos_launcher.sh" "$install_dir/toma" "${TOMA_DESKTOP_DIR:-$HOME/Desktop}"
fi
printf 'Тома установлена. Повторный запуск: %q\n' "$install_dir/toma"

if ! "$install_only"; then
    cleanup
    trap - EXIT
    exec "$install_dir/toma" "$@"
fi
