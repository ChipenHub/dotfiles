#!/usr/bin/env bash
set -euo pipefail

dotfiles_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# 直接安装到 $HOME 下的目标。
home_links=(
  .gitconfig.shared
  .codex
  .claude
  .pi
  .omp
  .gemini
  .hammerspoon
  .tmux.conf
  .vimrc
  .emacs
  .emacs.custom.el
)

# OMP keeps credentials and runtime state here; link only managed configuration.
omp_links=(
  .omp/agent/keybindings.yml
  .omp/agent/skills
  .omp/agent/extensions
)

# Antigravity keeps credentials and runtime state in ~/.gemini; link only managed configuration.
gemini_links=(
  .gemini/antigravity-cli/keybindings.json
  .gemini/config/skills
)

# OpenCode keeps credentials and runtime state in ~/.config/opencode; link only managed configuration.
# AGENTS.md is the standard global instruction file, sourced from the shared .agents tree.
opencode_links=(
  .config/opencode/opencode.jsonc
  .config/opencode/AGENTS.md
)

# 安装到 $HOME/.config 下的目标，对应仓库里的 .config/<name>。
config_links=(
  fish
  i3
  karabiner
  kitty
  nnn
  nvim
  ov
  tmux
  zed
)

install_git_include() {
  # Keep automatic global writes local, never through a dotfiles symlink.
  if [ -L "$HOME/.gitconfig" ]; then
    printf 'Refusing to write through symlink: %s\n' "$HOME/.gitconfig" >&2
    return 1
  fi
  if ! git config --file "$HOME/.gitconfig" --get-all include.path | grep -Fxq '~/.gitconfig.shared'; then
    local config_tmp
    config_tmp="$(mktemp "$HOME/.gitconfig.XXXXXX")"
    printf '[include]\n\tpath = ~/.gitconfig.shared\n' > "$config_tmp"
    if [ -f "$HOME/.gitconfig" ]; then
      cat "$HOME/.gitconfig" >> "$config_tmp"
    fi
    mv "$config_tmp" "$HOME/.gitconfig"
  fi
}

# Some installed files come from another repository path instead of the matching one.
source_for() {
  case "$1" in
    .config/opencode/AGENTS.md) printf '%s\n' "$dotfiles_dir/.agents/AGENTS.md" ;;
    *) printf '%s\n' "$dotfiles_dir/$1" ;;
  esac
}

# Named targets install only their own links; no arguments only lists targets.
if [ "$#" -eq 0 ]; then
  printf 'Usage: %s <target ... | all>\n' "$0"
  for name in "${home_links[@]}"; do
    target="${name#.}"
    [ "$name" != .gitconfig.shared ] || target=git
    printf '  %s -> ~/%s\n' "$target" "$name"
  done
  for name in "${config_links[@]}"; do
    printf '  %s -> ~/.config/%s\n' "$name" "$name"
  done
  for name in "${opencode_links[@]}"; do
    printf '  opencode -> ~/%s\n' "$name"
  done
  exit 0
fi

if [ "$#" -ne 1 ] || [ "$1" != all ]; then
  selected_paths=()
  for target in "$@"; do
    matched=false
    for name in "${home_links[@]}" "${config_links[@]/#/.config/}" .config/opencode; do
      key="${name#.}"
      key="${key#config/}"
      [ "$name" != .gitconfig.shared ] || key=git
      if [ "$target" = "$key" ]; then
        paths=("$name")
        [ "$name" != .omp ] || paths=("${omp_links[@]}")
        [ "$name" != .gemini ] || paths=("${gemini_links[@]}")
        [ "$name" != .config/opencode ] || paths=("${opencode_links[@]}")
        for path in "${paths[@]}"; do
          if [ -e "$HOME/$path" ] || [ -L "$HOME/$path" ]; then
            if [ ! -L "$HOME/$path" ] || [ "$(readlink "$HOME/$path")" != "$(source_for "$path")" ]; then
              printf 'Refusing to overwrite: %s\n' "$HOME/$path" >&2
              exit 1
            fi
          fi
        done
        selected_paths+=("${paths[@]}")
        matched=true
        break
      fi
    done
    if [ "$matched" = false ]; then
      printf 'Unknown target: %s\n' "$target" >&2
      exit 1
    fi
  done
  for name in "${selected_paths[@]}"; do
    mkdir -p "$(dirname "$HOME/$name")"
    if [ ! -L "$HOME/$name" ]; then
      ln -s "$(source_for "$name")" "$HOME/$name"
    fi
    printf 'Linked: %s -> %s\n' "$HOME/$name" "$(source_for "$name")"
    if [ "$name" = .gitconfig.shared ]; then
      install_git_include
    fi
  done
  exit 0
fi

if ! command -v stow >/dev/null 2>&1; then
  echo "missing: stow" >&2
  echo "install it with: brew install stow" >&2
  exit 1
fi

contains() {
  local wanted="$1" item
  shift
  for item in "$@"; do
    [ "$item" = "$wanted" ] && return 0
  done
  return 1
}

# 不带参数时只列出目标；all 保留原来的全量安装行为。
if [ "$#" -eq 0 ]; then
  echo "Usage: $0 <target> [target ...] | all"
  for name in "${home_links[@]}"; do
    printf '  %-18s %s\n' "${name#.}" "\$HOME/$name"
  done
  for name in "${config_links[@]}"; do
    printf '  %-18s %s\n' "$name" "\$HOME/.config/$name"
  done
  exit 0
fi

if [ "$#" -ne 1 ] || [ "$1" != all ]; then
  selected_home=()
  selected_config=()
  for target in "$@"; do
    if contains ".$target" "${home_links[@]}"; then
      selected_home+=(".$target")
    elif contains "$target" "${config_links[@]}"; then
      selected_config+=("$target")
    else
      echo "unknown target: $target (run $0 to list targets)" >&2
      exit 1
    fi
  done
  # Bash 3.2 treats empty arrays as unset under nounset.
  home_links=(${selected_home[@]+"${selected_home[@]}"})
  config_links=(${selected_config[@]+"${selected_config[@]}"})
fi

regex_escape() {
  printf '%s' "$1" | perl -pe 's/([\\.\[\]{}()+*?^$|])/\\$1/g'
}


# OMP and Antigravity use the same explicit leaf links for named and full installs.
# Their absolute links and local runtime state must not be managed by Stow.
ignore_args=(--ignore='^\.omp($|/)' --ignore='^\.gemini($|/)')
if [ "${#config_links[@]}" -eq 0 ]; then
  ignore_args+=(--ignore='^\.config($|/)')
fi

# 顶层只允许 home_links 和 .config；其他仓库文件都不 stow。
shopt -s nullglob dotglob
for path in "$dotfiles_dir"/*; do
  name="$(basename "$path")"
  if [ "$name" = ".config" ] || contains "$name" ${home_links[@]+"${home_links[@]}"}; then
    continue
  fi
  ignore_args+=(--ignore="^$(regex_escape "$name")($|/)")
done

# .config 下面只允许 config_links。
for path in "$dotfiles_dir/.config"/*; do
  name="$(basename "$path")"
  if contains "$name" ${config_links[@]+"${config_links[@]}"}; then
    continue
  fi
  ignore_args+=(--ignore="^\.config/$(regex_escape "$name")($|/)")
done
shopt -u nullglob dotglob

# Stow refuses absolute symlinks in a package. These are runtime-managed links,
# so leave their installation to their owner.
managed_roots=()
for name in ${home_links[@]+"${home_links[@]}"}; do
  managed_roots+=("$dotfiles_dir/$name")
done
for name in ${config_links[@]+"${config_links[@]}"}; do
  managed_roots+=("$dotfiles_dir/.config/$name")
done

while IFS= read -r -d '' path; do
  case "$(readlink "$path")" in
    /*)
      relative_path="${path#"$dotfiles_dir"/}"
      ignore_args+=(--ignore="^$(regex_escape "$relative_path")$")
      ;;
  esac
done < <(find -H "${managed_roots[@]}" -type l -print0)

mkdir -p "$HOME/.config"

# 禁止目录折叠，避免把包含未选中配置的整个目录链接回去。
stow \
  --dir="$dotfiles_dir" \
  --target="$HOME" \
  --restow \
  --no-folding \
  --verbose=1 \
  "${ignore_args[@]}" \
  .

bash "$dotfiles_dir/.install.sh" omp gemini opencode

install_git_include
