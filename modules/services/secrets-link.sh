#!/usr/bin/env bash
set -euo pipefail

source_file=$1
destination=$2
owner=$3
group=$4
mode=$5

# Refuse unexpected storage objects rather than replacing or following them.
if [ -L "$source_file" ] || { [ -e "$source_file" ] && [ ! -f "$source_file" ]; }; then
    echo "Managed secret storage is not a regular file: $source_file" >&2
    exit 1
fi
if [ -e "$destination" ] && [ ! -f "$destination" ]; then
    echo "Secret destination is not a regular file: $destination" >&2
    exit 1
fi

temporary_dir=''
cleanup() {
    if [ -n "$temporary_dir" ]; then
        rm -f -- "$temporary_dir/secret" "$temporary_dir/link"
        rmdir -- "$temporary_dir"
    fi
}
trap cleanup EXIT

# Import the existing value before replacing the consumer path with a link.
# A private staging directory protects even an overly permissive original file.
if [ ! -e "$source_file" ] && [ -f "$destination" ]; then
    temporary_dir=$(mktemp -d "$(dirname "$source_file")/.bootstrap.XXXXXX")
    cp -- "$destination" "$temporary_dir/secret"
    chmod "$mode" "$temporary_dir/secret"
    chown "$owner:$group" "$temporary_dir/secret"
    mv -T -- "$temporary_dir/secret" "$source_file"
    printf 'Adopted existing secret file: %s -> %s\n' "$destination" "$source_file"
    cleanup
    temporary_dir=''
fi

if [ -f "$source_file" ]; then
    chmod "$mode" "$source_file"
    chown "$owner:$group" "$source_file"
fi

if [ -L "$destination" ] && [ "$(readlink -- "$destination")" = "$source_file" ]; then
    exit 0
fi

# Rename a staged symlink atomically; existing readers keep the old file open.
# With no initial value the link remains dangling until the first successful fetch.
mkdir -p -- "$(dirname "$destination")"
temporary_dir=$(mktemp -d "$(dirname "$destination")/.nixfleet-secret.XXXXXX")
ln -s -- "$source_file" "$temporary_dir/link"
mv -Tf -- "$temporary_dir/link" "$destination"
printf 'Prepared secret symlink: %s -> %s\n' "$destination" "$source_file"
