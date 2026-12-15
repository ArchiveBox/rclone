# ArchiveBox/rclone

This fork of [rclone v1.75.2](https://github.com/rclone/rclone/releases/tag/v1.75.2) speeds up access to individual snapshots on large S3-compatible archives, including Backblaze B2 through its S3 API.

**Patches in [v1.75.2-archivebox.2](https://github.com/ArchiveBox/rclone/releases/tag/v1.75.2-archivebox.2)**

| Change | Behavior | Upstream |
| --- | --- | --- |
| [S3 directory lookup](https://github.com/ArchiveBox/rclone/commit/448b767dd9a1f3ca70306857ea496ef223d26506) | With `--s3-directory-lookup`, the VFS can confirm a directory from one matching key. Opening a snapshot avoids listing thousands of sibling domains under a shared directory lock. Full directory reads still list every entry. | Fork only |
| [S3 retry handling](https://github.com/ArchiveBox/rclone/commit/071991002) | Stops rclone from repeating a retry budget the AWS SDK already exhausted. Enabled automatically. | [#10509](https://github.com/rclone/rclone/pull/10509) open |

On two fresh read-only mounts of the same B2 archive, three first reads took 125.50, 117.46 and 37.08 seconds with the retry patch alone. With directory lookup enabled they took 0.46, 0.62 and 0.55 seconds. Each file had the same SHA-256 on both mounts. Results depend on directory size and the provider.

**Install on Linux x86-64**

Install FUSE 3 and make sure your user can access `/dev/fuse`. These commands install the fork alongside your current rclone.

```sh
set -eu
base=https://github.com/ArchiveBox/rclone/releases/download/v1.75.2-archivebox.2
tmp=$(mktemp -d)
(
    cd "$tmp"
    curl -fLO "$base/rclone-linux-amd64"
    curl -fLO "$base/SHA256SUMS"
    sha256sum -c SHA256SUMS
    install -Dm755 rclone-linux-amd64 "$HOME/.local/bin/archivebox-rclone"
)
export PATH="$HOME/.local/bin:$PATH"
archivebox-rclone version
```

To build from source with Go 1.26 instead, run the following in a fresh directory.

```sh
git clone --depth 1 --branch v1.75.2-archivebox.2 https://github.com/ArchiveBox/rclone.git
cd rclone
mkdir -p "$HOME/.local/bin"
go build -trimpath -ldflags="-X github.com/rclone/rclone/fs.Version=v1.75.2-archivebox.2" -o "$HOME/.local/bin/archivebox-rclone" .
export PATH="$HOME/.local/bin:$PATH"
archivebox-rclone version
```

**Mount an existing ArchiveBox archive**

Use `archivebox-rclone config` to create an [S3 remote](https://rclone.org/s3/) named `archive`. For Backblaze B2 select the S3 backend and use the bucket's S3 endpoint. Enable directory lookup only for stores that list keys in lexicographic order. The pattern below assumes the mounted prefix contains `users/`. Replace `BUCKET/archive` with your archive prefix and start with an empty mountpoint.

```sh
mkdir -p "$HOME/archivebox-mount"
archivebox-rclone mount archive:BUCKET/archive "$HOME/archivebox-mount" \
    --read-only --vfs-links --vfs-cache-mode full --dir-cache-time 1h \
    --s3-directory-lookup '^users(/[^/]+(/(snapshots|crawls)(/[0-9]{8}(/[^/]+(/[0-9a-f-]{32,36})?)?)?)?)?$'
```

In a second terminal, open a known snapshot file and verify its contents. Stop the foreground mount with Ctrl-C. For capture, stop ArchiveBox before switching mounts, remove `--read-only`, and set cache limits for your disk. Follow [Setting Up Storage](https://github.com/ArchiveBox/ArchiveBox/wiki/Setting-Up-Storage#rclone) for container permissions and bind mounts. Mount only the archive at `/data/archive` and keep SQLite local. A managed Docker volume plugin has its own binary. Installing the host CLI leaves that plugin unchanged.

Directory lookup is opt-in. You can also put the pattern in the S3 remote's `directory_lookup` setting. Remove the flag or setting and remount to restore standard listing behavior. Allow pending uploads to finish before unmounting.

**Other upstream work**

As of December 15, 2026, all eight upstream PRs are open. The seven below are separate from this build. None have been merged or closed without merging.

- [#10080](https://github.com/rclone/rclone/pull/10080) prevents removed files from reappearing as broken entries.
- [#10127](https://github.com/rclone/rclone/pull/10127) reports premature end of input during chunked reads.
- [#10207](https://github.com/rclone/rclone/pull/10207) speeds up scanning the saved VFS cache at startup.
- [#10501](https://github.com/rclone/rclone/pull/10501) preserves cached writes when removal fails.
- [#10502](https://github.com/rclone/rclone/pull/10502) protects renamed files when old destination handles close.
- [#10503](https://github.com/rclone/rclone/pull/10503) stops streaming uploads after deletion.
- [#10504](https://github.com/rclone/rclone/pull/10504) protects renamed files when streaming destination handles close.

[Upstream rclone](https://github.com/rclone/rclone) · [Documentation](https://rclone.org/docs/) · [License](COPYING)
