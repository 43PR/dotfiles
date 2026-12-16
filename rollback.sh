#!/usr/bin/env bash
#
# 43PR/dotfiles snapshots + rollback
#
# Used two ways:
#   source rollback.sh      update.sh / update2.sh do this, then call
#                           snapshot_create before touching anything.
#   ./rollback.sh [cmd]     what you run when an update went wrong.
#
# Commands:
#   ./rollback.sh                 undo the most recent update
#   ./rollback.sh list            show saved snapshots
#   ./rollback.sh restore <ID>    go back to a specific snapshot
#   ./rollback.sh create          take a snapshot right now
#
# Options:
#   --dry-run         show what would be restored, change nothing
#   --yes             don't ask for confirmation
#   --restart-shell   restart Quickshell afterwards
#
# A snapshot (in ~/.local/state/43pr-dotfiles/snapshots/<ID>/) holds:
#   repo.head / repo.branch   the git commit the repo was on
#   repo-worktree.tar.gz      uncommitted + untracked edits inside the repo
#   home-files.tar.gz         REAL (non-symlink) files in ~/.config that the
#                             updater could replace, plus ~/.zshrc
#   links.list                every ~/.config symlink that points into the repo
#   packages.explicit         explicit package list (to report new installs)
#
# Restoring first takes a "pre-rollback" snapshot, so a rollback can itself
# be undone with:  ./rollback.sh restore <that ID>

RB_REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RB_SRC="$RB_REPO_DIR/.config"
RB_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/43pr-dotfiles/snapshots"
RB_KEEP="${RB_KEEP:-10}"          # how many snapshots to keep

# Extra paths (relative to $HOME) saved whole, even if the repo doesn't ship
# them. Add runtime-state dirs your update could disturb.
RB_EXTRA_PATHS=(
    ".config/quickshell/state"          # hub.json etc. (read by theme.py)
    ".local/state/43pr/state.json"      # theme.py: mode, preset, wallpaper, appearance
    ".cache/43pr/palette.json"          # theme.py: palette that `apply` re-renders from
)

# Only define these if the updater (which sources us) hasn't already.
declare -F info    >/dev/null || info()    { printf '\n\033[1;34m[INFO]\033[0m %s\n' "$1"; }
declare -F success >/dev/null || success() { printf '\n\033[1;32m[DONE]\033[0m %s\n' "$1"; }
declare -F warning >/dev/null || warning() { printf '\n\033[1;33m[WARN]\033[0m %s\n' "$1"; }
declare -F error   >/dev/null || error()   { printf '\n\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2; }

_snapshot_dirs() {   # newest first
    ls -1dr "$RB_ROOT"/*/ 2>/dev/null | sed 's:/$::'
}

_snapshot_default() {   # newest snapshot taken by an updater
    local d
    while IFS= read -r d; do
        [[ "$(cat "$d/label" 2>/dev/null)" == "pre-update" ]] && { printf '%s\n' "$d"; return 0; }
    done < <(_snapshot_dirs)
    return 1
}

_snapshot_prune() {
    local d n=0
    while IFS= read -r d; do
        n=$((n + 1))
        [[ "$n" -le "$RB_KEEP" ]] && continue
        git -C "$RB_REPO_DIR" update-ref -d "refs/43pr/snapshots/$(basename "$d")" 2>/dev/null
        rm -rf "$d"
    done < <(_snapshot_dirs)
}

# snapshot_create [label]
snapshot_create() {
    local label="${1:-manual}" stamp dir id p src rel
    local g=(git -C "$RB_REPO_DIR")

    stamp="$(date '+%Y-%m-%d_%H-%M-%S')"
    dir="$RB_ROOT/$stamp"
    mkdir -p "$RB_ROOT"
    mkdir "$dir" 2>/dev/null || { dir="$RB_ROOT/$stamp-$$"; mkdir -p "$dir" || return 1; }
    id="$(basename "$dir")"

    printf '%s\n' "$label" > "$dir/label"

    # 1. Repo: commit + uncommitted/untracked edits.
    if "${g[@]}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        "${g[@]}" rev-parse HEAD > "$dir/repo.head" 2>/dev/null
        "${g[@]}" rev-parse --abbrev-ref HEAD > "$dir/repo.branch" 2>/dev/null
        # A ref keeps the commit safe from `git gc` even after a rebase/reset.
        "${g[@]}" update-ref "refs/43pr/snapshots/$id" HEAD 2>/dev/null
        "${g[@]}" ls-files -m -o --exclude-standard -z 2>/dev/null \
            | tar -C "$RB_REPO_DIR" --null -T - --ignore-failed-read \
                  -czf "$dir/repo-worktree.tar.gz" 2>/dev/null
    fi

    # 2. Real files that the updater could replace or overwrite.
    local list="$dir/files.list"
    : > "$list"
    if [[ -d "$RB_SRC" ]]; then
        while IFS= read -r -d '' src; do
            rel="${src#"$RB_SRC"/}"
            if [[ "$rel" == ".zshrc" ]]; then p=".zshrc"; else p=".config/$rel"; fi
            [[ -f "$HOME/$p" && ! -L "$HOME/$p" ]] && printf '%s\0' "$p" >> "$list"
        done < <(find "$RB_SRC" \( -type f -o -type l \) -not -path '*/.git/*' -print0)
    fi
    [[ -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]] && printf '%s\0' ".zshrc" >> "$list"
    for p in "${RB_EXTRA_PATHS[@]}"; do
        [[ -e "$HOME/$p" ]] && printf '%s\0' "$p" >> "$list"
    done
    tar -C "$HOME" --null -T "$list" --ignore-failed-read \
        -czf "$dir/home-files.tar.gz" 2>/dev/null

    # 3. Which symlinks pointed into the repo (path<TAB>target, relative to $HOME).
    find -H "$HOME/.config" -type l -lname "$RB_SRC/*" -printf '.config/%P\t%l\n' \
        > "$dir/links.list" 2>/dev/null
    [[ -L "$HOME/.zshrc" && "$(readlink "$HOME/.zshrc")" == "$RB_SRC"/* ]] \
        && printf '.zshrc\t%s\n' "$(readlink "$HOME/.zshrc")" >> "$dir/links.list"

    # 4. Explicit packages (so a rollback can say what the update added).
    command -v pacman >/dev/null 2>&1 && pacman -Qqe 2>/dev/null | sort > "$dir/packages.explicit"

    # Export so the updater's own `exec bash "$0"` re-run (after --pull)
    # sees it and doesn't take a second, post-pull snapshot.
    export DOTFILES_SNAPSHOT_DIR="$dir"

    _snapshot_prune
    if [[ "$label" == "pre-update" ]]; then
        info "Snapshot saved ($id). If this update breaks something: $RB_REPO_DIR/rollback.sh"
    else
        info "Snapshot saved ($id, $label)."
    fi
}

snapshot_list() {
    local d head label
    if [[ -z "$(_snapshot_dirs)" ]]; then
        info "No snapshots yet."
        return 1
    fi
    printf '\n%-24s %-14s %s\n' "ID" "LABEL" "COMMIT"
    while IFS= read -r d; do
        label="$(cat "$d/label" 2>/dev/null)"
        head="$(cut -c1-8 "$d/repo.head" 2>/dev/null)"
        printf '%-24s %-14s %s\n' "$(basename "$d")" "${label:--}" "${head:--}"
    done < <(_snapshot_dirs)
    printf '\nRestore with: %s/rollback.sh restore <ID>\n' "$RB_REPO_DIR"
}

# snapshot_restore [id]
snapshot_restore() {
    local id="${1:-}" dir head branch cur p t l f ans added
    local g=(git -C "$RB_REPO_DIR")

    if [[ -z "$id" ]]; then
        dir="$(_snapshot_default)" || { error "No update snapshot found. Run: ./rollback.sh list"; return 1; }
    else
        dir="$RB_ROOT/$id"
    fi
    [[ -d "$dir" ]] || { error "Snapshot not found: ${id:-<none>}"; return 1; }
    id="$(basename "$dir")"

    head="$(cat "$dir/repo.head" 2>/dev/null)"
    branch="$(cat "$dir/repo.branch" 2>/dev/null)"
    cur="$("${g[@]}" rev-parse HEAD 2>/dev/null)"

    info "Snapshot $id ($(cat "$dir/label" 2>/dev/null))"
    if [[ -n "$head" ]]; then
        printf '  repo:   %s -> %s\n' "${cur:0:8}" "${head:0:8}"
        [[ "$cur" != "$head" ]] && "${g[@]}" diff --stat "$head" HEAD 2>/dev/null | tail -n 1 | sed 's/^/          /'
    fi
    [[ -s "$dir/home-files.tar.gz" ]] && printf '  files:  %s real config file(s) will be restored\n' \
        "$(tar -tzf "$dir/home-files.tar.gz" | grep -vc '/$')"
    [[ -s "$dir/links.list" ]] && printf '  links:  %s symlink(s) will be re-checked\n' "$(wc -l < "$dir/links.list")"

    if [[ "${RB_DRY:-0}" -eq 1 ]]; then
        info "Dry run: nothing was changed."
        return 0
    fi

    if [[ "${RB_YES:-0}" -ne 1 ]]; then
        printf '\nRestore this snapshot? Your current state is saved first. [y/N] '
        read -r ans
        [[ "$ans" =~ ^[Yy] ]] || { info "Cancelled."; return 1; }
    fi

    # Safety net: make the rollback itself undoable.
    snapshot_create pre-rollback

    # 1. Repo back to the saved commit, then re-apply uncommitted edits.
    if [[ -n "$head" ]] && "${g[@]}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        if [[ -n "$branch" && "$branch" != "HEAD" && "$("${g[@]}" rev-parse --abbrev-ref HEAD)" != "$branch" ]]; then
            "${g[@]}" checkout -q -f "$branch" || warning "Could not switch back to branch $branch."
        fi
        if "${g[@]}" reset --hard -q "$head"; then
            [[ -s "$dir/repo-worktree.tar.gz" ]] && tar -xzf "$dir/repo-worktree.tar.gz" -C "$RB_REPO_DIR"
            success "Repo restored to ${head:0:8}."
        else
            error "git reset failed; repo left as it was."
            return 1
        fi
    fi

    # 2. Real config files. Remove a symlink in the way first so tar can never
    #    write *through* it into the repo.
    if [[ -s "$dir/home-files.tar.gz" ]]; then
        while IFS= read -r f; do
            [[ -L "$HOME/$f" ]] && rm -f "$HOME/$f"
        done < <(tar -tzf "$dir/home-files.tar.gz" | grep -v '/$')
        tar -xzf "$dir/home-files.tar.gz" -C "$HOME" && success "Config files restored."
    fi

    # 3. Drop links the update added for files the old version doesn't have.
    while IFS= read -r -d '' l; do
        t="$(readlink "$l")"
        [[ "$t" == "$RB_SRC"/* && ! -e "$l" ]] && rm -f "$l"
    done < <(find -H "$HOME/.config" -type l -print0 2>/dev/null)

    # 4. Re-create links that existed before. A real file already sitting
    #    there (restored in step 2) always wins.
    if [[ -f "$dir/links.list" ]]; then
        while IFS=$'\t' read -r p t; do
            [[ -n "$p" ]] || continue
            [[ -e "$HOME/$p" && ! -L "$HOME/$p" ]] && continue
            [[ -L "$HOME/$p" && "$(readlink "$HOME/$p")" == "$t" ]] && continue
            mkdir -p "$(dirname "$HOME/$p")"
            ln -sfn "$t" "$HOME/$p"
        done < "$dir/links.list"
        success "Links repaired."
    fi

    # 5. Regenerate theme outputs from the restored palette, reload desktop.
    if command -v python3 >/dev/null 2>&1 && [[ -f "$HOME/.config/43pr/bin/theme.py" ]]; then
        python3 "$HOME/.config/43pr/bin/theme.py" apply \
            && success "Theme regenerated." || warning "theme.py apply failed."
    fi
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 && success "Hyprland reloaded."
    fi
    if [[ "${RB_RESTART:-0}" -eq 1 ]]; then
        pkill -x qs 2>/dev/null || true
        for _ in $(seq 20); do pgrep -x qs >/dev/null || break; sleep 0.2; done
        QS_ICON_THEME="${QS_ICON_THEME:-Papirus}" setsid -f qs -d >/dev/null 2>&1
        success "Quickshell restarted."
    else
        warning "Quickshell was not restarted. If the bar looks off, re-run with --restart-shell."
    fi

    # 6. Packages can't be un-installed safely; just report them.
    if [[ -f "$dir/packages.explicit" ]] && command -v pacman >/dev/null 2>&1; then
        added="$(comm -13 "$dir/packages.explicit" <(pacman -Qqe | sort) | tr '\n' ' ')"
        if [[ -n "${added// /}" ]]; then
            warning "Packages installed since this snapshot (NOT removed automatically):"
            printf '  %s\n  Remove with: sudo pacman -Rns %s\n' "$added" "$added"
            printf '  (the list may include packages you installed yourself)\n'
        fi
    fi

    success "Rolled back to snapshot $id. Undo the rollback with: ./rollback.sh restore $(basename "${DOTFILES_SNAPSHOT_DIR:-}")"
}

rollback_main() {
    set -uo pipefail
    local arg pos=() cmd
    RB_DRY=0; RB_YES=0; RB_RESTART=0

    if [[ "${EUID}" -eq 0 ]]; then
        error "Do not run this script as root."
        return 1
    fi

    for arg in "$@"; do
        case "$arg" in
            --dry-run)       RB_DRY=1 ;;
            --yes|-y)        RB_YES=1 ;;
            --restart-shell) RB_RESTART=1 ;;
            -h|--help)       sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; return 0 ;;
            -*)              error "Unknown option: $arg"; return 1 ;;
            *)               pos+=("$arg") ;;
        esac
    done

    cmd="${pos[0]:-restore}"
    case "$cmd" in
        list)    snapshot_list ;;
        create)  snapshot_create manual ;;
        restore) snapshot_restore "${pos[1]:-}" ;;
        *)       snapshot_restore "$cmd" ;;   # ./rollback.sh <ID>
    esac
}

# Run only when executed, not when sourced. Everything above is already
# parsed, so a `git reset` that rewrites this file mid-run is harmless.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    rollback_main "$@"; exit $?
fi
