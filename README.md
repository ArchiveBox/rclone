# ArchiveBox/rclone

This fork of [rclone v1.76.1](https://github.com/rclone/rclone/releases/tag/v1.76.1) speeds up access to individual snapshots on large S3-compatible archives, including Backblaze B2 through its S3 API.

**Patches included in [v1.76.1-archivebox.3](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.3)**

| Change | Behavior | Upstream |
| --- | --- | --- |
| [#10080](https://github.com/rclone/rclone/pull/10080) | Prevents a file opened during removal from reappearing as a broken entry. | Open |
| [#10127](https://github.com/rclone/rclone/pull/10127) | Reports premature end of input during chunked reads, including reopens. | Open |
| [#10207](https://github.com/rclone/rclone/pull/10207) | Speeds up scanning the on-disk VFS cache at startup. | Open |
| [#10501](https://github.com/rclone/rclone/pull/10501) | Preserves cached writes when file removal fails. | Open |
| [#10502](https://github.com/rclone/rclone/pull/10502) | Protects renamed files when an old destination handle closes. | Open |
| [#10503](https://github.com/rclone/rclone/pull/10503) | Stops streaming uploads when the file is removed. | Open |
| [#10504](https://github.com/rclone/rclone/pull/10504) | Protects renamed files when a streaming destination handle closes. | Open |
| [#10509](https://github.com/rclone/rclone/pull/10509) | Stops rclone from repeating a retry budget the AWS SDK already exhausted. | Open |
| [S3 directory lookup](https://github.com/ArchiveBox/rclone/commit/448b767dd9a1f3ca70306857ea496ef223d26506) | With `--s3-directory-lookup`, the VFS can confirm a directory from one matching key. Opening a snapshot avoids listing thousands of sibling domains under a shared directory lock. Full directory reads still list every entry. | Fork only |
| [FUSE cancellation](https://github.com/ArchiveBox/rclone/commit/b6117626a) | Cancels interrupted directory lookups, attribute reads and waits for cache locks. | Fork only |
| [Cached ranges](https://github.com/ArchiveBox/rclone/commit/29f7e5950) | Returns immediately when the requested byte range is already cached. | Fork only |
| [Shared prefixes](https://github.com/ArchiveBox/rclone/commit/e2dc3b51d) | Checks the exact directory and symlink when a sibling such as `site.com.au` sorts before `site.com/`. | Fork only |
| [VFS statistics](https://github.com/ArchiveBox/rclone/commit/b09a32728) | Releases parent directory locks before counting children so a slow listing during `vfs/stats` leaves unrelated paths accessible. | Fork only |
| [S3 file size](https://github.com/ArchiveBox/rclone/commit/2b0c0691f06e585c27d6ba89cc358e97fa44c682) | Synchronizes size updates from S3 reads with concurrent VFS range checks. | Fork only |
| [Docker build](https://github.com/ArchiveBox/rclone/commit/b856bc3af) | Keeps temporary build cache files outside the source tree. | Fork only |

[Compare the full patch set with upstream](https://github.com/ArchiveBox/rclone/compare/90b51bb9bccc1df9ab0edb9524b30345315ab00b...main).

**Install on Linux x86-64**

Install FUSE 3 and make sure your user can access `/dev/fuse`. These commands install the fork alongside your current rclone.

```sh
set -eu
base=https://github.com/ArchiveBox/rclone/releases/download/v1.76.1-archivebox.3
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
git clone --depth 1 --branch v1.76.1-archivebox.3 https://github.com/ArchiveBox/rclone.git
cd rclone
mkdir -p "$HOME/.local/bin"
go build -trimpath -ldflags="-X github.com/rclone/rclone/fs.Version=v1.76.1-archivebox.3" -o "$HOME/.local/bin/archivebox-rclone" .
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

**Benchmarks**

| B2 snapshot<br>First read of `htmltotext.txt` | [v1.75.2 + retry fix](https://github.com/ArchiveBox/rclone/commit/071991002a27cd84a4fe7263434d4e8017ff8c0d) | [v1.76.1-archivebox.3](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.3)<br>`--s3-directory-lookup` | Speedup |
| --- | ---: | ---: | ---: |
| localnewsmatters.org · 2026-10-20 | 125.50 s | 0.56 s | 224× |
| github.com · 2026-10-20 | 117.46 s | 0.58 s | 203× |
| github.com · 2026-12-14 | 37.08 s | 0.47 s | 79× |

| [VFS cache scan](https://github.com/rclone/rclone/pull/10207)<br>10,000 files in 100 directories | `filepath.Walk` | `filepath.WalkDir` |
| --- | ---: | ---: |
| Time per scan · warm macOS filesystem | 25.35–26.34 ms | 9.97–10.39 ms |
| Memory allocated per scan | 5.11 MB | 2.53 MB |

- [Lookup cancellation](vfs/dir_context_test.go) — **145 µs** during an HTTP listing, **20 µs** waiting for a directory lock (median of 10 runs on macOS arm64).
- [S3 retry exhaustion](https://github.com/rclone/rclone/pull/10509) — **2 → 1** SDK calls per failed `GetObject` (connection refused, `--low-level-retries 2`).

[Upstream rclone](https://github.com/rclone/rclone) · [Documentation](https://rclone.org/docs/) · [License](COPYING)
