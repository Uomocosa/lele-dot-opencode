#!/usr/bin/env bash
# Link the opencode skill groups where Claude Code looks for them. Idempotent.
#   agnostic, agents -> ~/.claude/skills (every project)
#   rust, python     -> <project>/.claude/skills of each git repo under ~/Syncthing with a Cargo.toml, or a
#                       pyproject.toml / pixi.toml; `rust` also into the workspace folder "[R] Rust"
# Project links are listed in the repo's .git/info/exclude, so git never sees them.
# Only links that point into the skills repo are changed or pruned; everything else is left alone.
set -euo pipefail
shopt -s nullglob
src="$HOME/.config/opencode/skills"
root="$HOME/Syncthing"
workspace="$root/[R] Rust"

# link_groups <skills folder> <group>...
link_groups() {
    local dst="$1" group dir name link target
    shift
    declare -A want=()
    for group in "$@"; do
        for dir in "$src/$group"/*/; do
            [ -f "$dir/SKILL.md" ] && want["$(basename "$dir")"]="$dir"
        done
    done
    mkdir -p "$dst"
    for link in "$dst"/*; do
        [ -L "$link" ] || continue
        target="$(readlink "$link")"
        name="$(basename "$link")"
        [[ "$target" == "$src"/* && -z "${want[$name]:-}" ]] || continue
        rm "$link"; echo "removed $link"
    done
    for name in "${!want[@]}"; do
        link="$dst/$name"
        if [ -L "$link" ]; then
            target="$(readlink "$link")"
            [ "$target" = "${want[$name]}" ] && continue
            [[ "$target" == "$src"/* ]] || { echo "skip $link (not ours)"; continue; }
        elif [ -e "$link" ]; then
            echo "skip $link (real folder)"; continue
        fi
        ln -sfn "${want[$name]}" "$link"; echo "linked $link"
    done
}

# exclude_links <repo>: list our links between two marker lines in .git/info/exclude
exclude_links() {
    local repo="$1" file link new
    local start="# >>> opencode skill links" end="# <<< opencode skill links"
    file="$repo/.git/info/exclude"
    mkdir -p "$(dirname "$file")"; touch "$file"
    new="$(sed "/^$start\$/,/^$end\$/d" "$file"
        echo "$start"
        for link in "$repo/.claude/skills"/*; do
            [ -L "$link" ] && [[ "$(readlink "$link")" == "$src"/* ]] && echo "/.claude/skills/$(basename "$link")"
        done
        echo "$end")"
    [ "$new" = "$(cat "$file")" ] || printf '%s\n' "$new" >"$file"
}

[ -d "$src/agnostic" ] && [ -d "$src/agents" ] || { echo "no skill groups in $src" >&2; exit 1; }
link_groups "$HOME/.claude/skills" agnostic agents
[ -d "$workspace" ] && link_groups "$workspace/.claude/skills" rust

find "$root" -maxdepth 5 \( -name node_modules -o -name target -o -name __OLD__ -o -name '.*' ! -name .git \) -prune \
    -o -name .git -type d -print -prune | while IFS= read -r git; do
    repo="$(dirname "$git")"
    groups=()
    [ -f "$repo/Cargo.toml" ] && groups+=(rust)
    { [ -f "$repo/pyproject.toml" ] || [ -f "$repo/pixi.toml" ]; } && groups+=(python)
    [ ${#groups[@]} -gt 0 ] || continue
    link_groups "$repo/.claude/skills" "${groups[@]}"
    exclude_links "$repo"
done
