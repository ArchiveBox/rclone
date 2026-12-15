#!/bin/sh
# Keep the install in one compound command so an interrupted download of
# this script can't execute a partial install.
(
    set -eu
    version=v1.76.1-archivebox.4
    base="https://github.com/ArchiveBox/rclone/releases/download/$version"
    case "$(uname -sm)" in
        'Linux x86_64') asset=rclone-linux-amd64 ;;
        *) echo "The binary requires Linux x86-64. Build from source at https://github.com/ArchiveBox/rclone#install" >&2; exit 1 ;;
    esac

    bin="${HOME:?}/.local/bin"
    mkdir -p "$bin"
    # Download beside the destination so the verified binary can replace
    # the old version atomically, even if it is currently running.
    tmp=$(mktemp -d "$bin/.archivebox-rclone.XXXXXXXX")
    trap 'rm -f "$tmp/$asset" "$tmp/SHA256SUMS" && rmdir "$tmp"' EXIT
    cd "$tmp"
    curl -fsSLO "$base/$asset"
    curl -fsSLO "$base/SHA256SUMS"
    sha256sum -c SHA256SUMS
    chmod 755 "$asset"
    mv -fT "$asset" "$bin/archivebox-rclone"
    echo "Installed $version in $bin/archivebox-rclone"
    case ":${PATH}:" in
        *:"$bin":*) ;;
        *) echo "Add $bin to your PATH to run archivebox-rclone." ;;
    esac
)
