#!/bin/sh
#
# linkbin
#
# Create symbolic links in ~/bin (or another directory) for the given
# files. Handy for keeping stuff in version control without needing
# complex PATH statements.
#
# The default destination depends on the name we are invoked as:
#   linkbin  -> ~/bin
#   linkdot  -> ~/
#   linklisp -> ~/.emacs.d
#
# Use -i to install those guises into ~/bin.
#

me=${0##*/}
force=
quiet=
install=
dest=

case "${me%.*}" in
    linkdot) default_dest="${HOME}" ;;
    linklisp) default_dest="${HOME}/.emacs.d" ;;
    *) default_dest="${HOME}/bin" ;;
esac

usage() {
    cat >&2 <<EOF
Usage: $me [options] file...
  -h            show usage info
  -b <path>     destination directory (default: $default_dest)
  -f            replace existing symlinks
  -q            quiet
  -i            install self as linkbin, linkdot and linklisp in ~/bin
EOF
    exit 1
}

say() {
    [ -n "$quiet" ] || printf '%s\n' "$*"
}

# Absolute path of $1 without needing realpath(1)
abs_path() {
    case "$1" in
        /*) printf '%s\n' "$1" ;;
        *) printf '%s/%s\n' "$(pwd -P)" "$1" ;;
    esac
}

# Absolute path of $1 with any symlinks to it followed
resolve_path() {
    path=$1
    while [ -L "$path" ]; do
        link=$(readlink "$path")
        case "$link" in
            /*) path=$link ;;
            *) path="$(dirname "$path")/$link" ;;
        esac
    done
    abs_path "$path"
}

# link_file <src> <target>
link_file() {
    src=$(abs_path "$1")
    target=$2

    # Only ever replace symlinks, never real files
    if [ -L "$target" ] && [ -n "$force" ]; then
        say "Removing existing $target"
        rm -f "$target"
    fi

    if [ -L "$target" ] || [ -e "$target" ]; then
        say "Skipping $1, $target already there (-f to override)"
    elif ln -s "$src" "$target"; then
        say "Linking $src to $target"
    else
        return 1
    fi
}

while getopts "hb:fqi" opt; do
    case "$opt" in
        b) dest=$OPTARG ;;
        f) force=1 ;;
        q) quiet=1 ;;
        i) install=1 ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))

if [ -n "$install" ]; then
    dest=${dest:-${HOME}/bin}
else
    [ $# -gt 0 ] || usage
    dest=${dest:-$default_dest}
fi

dest=${dest%/}
if [ ! -d "$dest" ]; then
    echo "$me: $dest isn't a directory" >&2
    exit 1
fi

rc=0
if [ -n "$install" ]; then
    real_me=$(resolve_path "$0")
    for name in linkbin linkdot linklisp; do
        link_file "$real_me" "$dest/$name" || rc=1
    done
else
    for file in "$@"; do
        file=${file%/}
        if [ ! -e "$file" ]; then
            echo "$me: $file doesn't exist" >&2
            rc=1
            continue
        fi
        link_file "$file" "$dest/${file##*/}" || rc=1
    done
fi

exit $rc
