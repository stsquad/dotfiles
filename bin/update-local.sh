#!/bin/sh
#
# update-local
#
# Update the packages installed in my home directory by the various
# language package managers (cargo, pipx, uv, npm, rustup) and the
# tools that update themselves (claude, goose).
#
# Each manager provides <name>_detect, <name>_count and <name>_update.
#

me=${0##*/}
managers="cargo pipx uv npm rustup claude goose"
dry_run=

usage() {
    cat >&2 <<EOF
Usage: $me [options] [manager...]
  -h            show usage info
  -a            update all discovered managers
  -l            list discovered managers and package counts
  -n            dry run, show commands without running them

Managers: $managers (npx is an alias for npm)
EOF
    exit 1
}

have() {
    command -v "$1" >/dev/null 2>&1
}

# Echo a command, then run it unless this is a dry run
run() {
    printf '+ %s\n' "$*"
    [ -n "$dry_run" ] || "$@"
}

#
# cargo: crates from `cargo install`
#
cargo_detect() {
    have cargo
}

cargo_count() {
    cargo install --list | grep -c '^[^ ]'
}

cargo_update() {
    if have cargo-install-update; then
        run cargo install-update -a
        return
    fi

    # Lines look like "name vX.Y.Z (source):" with the source missing
    # for crates.io installs
    cargo install --list | grep '^[^ ]' | {
        rc=0
        while read -r name _ src; do
            src=${src%:}
            src=${src#(}
            src=${src%)}
            case "$src" in
                "")
                    run cargo install "$name" || rc=1 ;;
                http*|git*|ssh*)
                    run cargo install --git "${src%%#*}" "$name" || rc=1 ;;
                *)
                    echo "skipping $name, built from local path $src" ;;
            esac
        done
        return $rc
    }
}

#
# pipx: python applications
#
pipx_detect() {
    have pipx
}

pipx_count() {
    pipx list --short 2>/dev/null | grep -c .
}

pipx_update() {
    run pipx upgrade-all
}

#
# uv: python tools from `uv tool install`
#
uv_detect() {
    have uv
}

uv_count() {
    uv tool list 2>/dev/null | grep -v -e '^-' -e '^No tools' | grep -c .
}

uv_update() {
    run uv tool upgrade --all
}

#
# npm: packages in ~/node_modules (driven by ~/package.json)
#
npm_detect() {
    have npm && [ -f "${HOME}/package.json" ]
}

npm_count() {
    npm --prefix "$HOME" ls --depth=0 --parseable 2>/dev/null | grep -c /node_modules/
}

npm_update() {
    run npm --prefix "$HOME" update
}

#
# rustup: rust toolchains
#
rustup_detect() {
    have rustup
}

rustup_count() {
    rustup toolchain list 2>/dev/null | grep -c .
}

rustup_update() {
    run rustup update
}

#
# claude: Claude Code, which updates itself
#
claude_detect() {
    have claude
}

claude_count() {
    echo 1
}

claude_update() {
    run claude update
}

#
# goose: Goose CLI, which updates itself
#
goose_detect() {
    have goose
}

goose_count() {
    echo 1
}

goose_update() {
    run goose update
}

# Print the managers that are present and have something installed
discover() {
    for m in $managers; do
        if "${m}_detect" && [ "$("${m}_count")" -gt 0 ]; then
            echo "$m"
        fi
    done
}

list_managers() {
    for m in $managers; do
        if "${m}_detect"; then
            printf '%-8s %s packages\n' "$m" "$("${m}_count")"
        else
            printf '%-8s not found\n' "$m"
        fi
    done
}

all=
list=
while getopts "haln" opt; do
    case "$opt" in
        a) all=1 ;;
        l) list=1 ;;
        n) dry_run=1 ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))

if [ -n "$list" ]; then
    list_managers
    exit 0
fi

if [ -n "$all" ]; then
    set -- $(discover)
fi

[ $# -gt 0 ] || usage

rc=0
for m in "$@"; do
    [ "$m" = npx ] && m=npm
    case " $managers " in
        *" $m "*) ;;
        *) echo "$me: unknown manager $m" >&2; rc=1; continue ;;
    esac

    if ! "${m}_detect"; then
        echo "$me: $m not found" >&2
        rc=1
        continue
    fi

    echo "==> $m"
    "${m}_update" || { echo "$me: $m update failed" >&2; rc=1; }
done

exit $rc
