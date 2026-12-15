<p align="center">
  <a href="https://archivebox.io"><img src="https://archivebox.io/icon.png" height="64" alt="ArchiveBox"></a>
  &nbsp;&nbsp;&nbsp;
  <a href="https://rclone.org"><img src="graphics/logo/logo_symbol/logo_symbol_color_128px.png" height="64" alt="rclone"></a>
</p>

<h1 align="center">ArchiveBox/rclone</h1>

<p align="center">
  A fork of <a href="https://rclone.org">rclone</a> with faster S3 directory lookups and fixes for concurrent reads and writes.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#mount">Mount</a> ·
  <a href="#patches">Patches</a> ·
  <a href="#benchmarks">Benchmarks</a>
</p>

- **S3 mounts** — Look up a file or directory by name without listing every entry in its parent directory.
- **VFS cache** — Scan the disk cache faster at startup and serve byte ranges as soon as they’re cached.
- **Concurrent writes** — Preserve pending writes when a delete fails and prevent an old upload from overwriting a newly renamed file.
- **Transfers** — Detect truncated downloads after a reconnect and avoid repeating the AWS SDK’s S3 retries.

## Install

**Linux x86-64** · [v1.76.1-archivebox.4](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.4) · Pre-release

```sh
curl -fsSL https://raw.githubusercontent.com/ArchiveBox/rclone/main/install.sh | sh
```

The [installer](install.sh) verifies the download and installs `~/.local/bin/archivebox-rclone` alongside `rclone`.

<details>
<summary>Build from source with Go 1.26</summary>

```sh
git clone --depth 1 --branch v1.76.1-archivebox.4 https://github.com/ArchiveBox/rclone.git
cd rclone
mkdir -p "$HOME/.local/bin"
go build -trimpath -ldflags="-X github.com/rclone/rclone/fs.Version=v1.76.1-archivebox.4" -o "$HOME/.local/bin/archivebox-rclone" .
export PATH="$HOME/.local/bin:$PATH"
archivebox-rclone version
```

</details>

## Mount

Install FUSE 3 and use `archivebox-rclone config` to create an [S3 remote](https://rclone.org/s3/) named `storage`.
Replace `BUCKET` with your bucket name. For Backblaze B2, use the bucket’s S3 endpoint.

```sh
mkdir -p "$HOME/s3-mount"
archivebox-rclone mount storage:BUCKET "$HOME/s3-mount" --read-only --vfs-cache-mode full
```

Direct lookups are automatic. Reading a directory still lists all its entries.

- **Read-write mounts** — Set [VFS cache limits](https://rclone.org/commands/rclone_mount/#vfs-file-caching) for your disk and remove `--read-only`. Let pending uploads finish before unmounting.
- **Docker volume plugins** — Install the fork inside the plugin. The plugin runs its own copy of rclone.

## Patches

The [Linux build](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.4) includes all eight changes proposed upstream and the additional patches below.
[Compare with rclone v1.76.1](https://github.com/ArchiveBox/rclone/compare/90b51bb9bccc1df9ab0edb9524b30345315ab00b...v1.76.1-archivebox.4)

| Area | What changes | Upstream PR |
| --- | --- | --- |
| S3 retries | Stops repeating a request once the AWS SDK has exhausted its retries. | [#10509](https://github.com/rclone/rclone/pull/10509) · Open |
| Cache startup | Scans the saved cache without an extra file status lookup for each entry. | [#10207](https://github.com/rclone/rclone/pull/10207) · Open |
| Chunked reads | Reports an error if a download ends early, even after reopening the file. | [#10127](https://github.com/rclone/rclone/pull/10127) · Open |
| File removal | Keeps a concurrent open from bringing back a deleted file. | [#10080](https://github.com/rclone/rclone/pull/10080) · Open |
| Cached writes | Preserves pending writes if remote deletion fails. | [#10501](https://github.com/rclone/rclone/pull/10501) · Open |
| Renames | Protects the replacement file when an old destination handle closes. | [#10502](https://github.com/rclone/rclone/pull/10502) · Open |
| Streaming uploads | Stops the upload when the file is removed. | [#10503](https://github.com/rclone/rclone/pull/10503) · Open |
| Streaming renames | Keeps an old upload from overwriting a file renamed into its place. | [#10504](https://github.com/rclone/rclone/pull/10504) · Open |

| Additional patch | What changes |
| --- | --- |
| [S3 lookups](https://github.com/ArchiveBox/rclone/commit/22be1a8b05ef413749a5b2aa36d4a4167844f9a7) | Resolves files, directories and symlinks across listing pages in any order. |
| [Shared prefixes](https://github.com/ArchiveBox/rclone/commit/e2dc3b51d) | Distinguishes an exact match from longer names with the same prefix. |
| [VFS statistics](https://github.com/ArchiveBox/rclone/commit/b09a32728) | Keeps other paths accessible while `vfs/stats` waits on a slow directory. |
| [FUSE cancellation](https://github.com/ArchiveBox/rclone/commit/b6117626a) | Lets interrupted lookups stop waiting for metadata and cache locks. |
| [Cached ranges](https://github.com/ArchiveBox/rclone/commit/29f7e5950) | Returns cached bytes as soon as another downloader has filled the requested range. |
| [S3 file size](https://github.com/ArchiveBox/rclone/commit/2b0c0691f06e585c27d6ba89cc358e97fa44c682) | Synchronizes size updates with concurrent reads of cached ranges. |
| [Docker build](https://github.com/ArchiveBox/rclone/commit/b856bc3af) | Keeps temporary build files outside the source tree. |

## Benchmarks

**Open and read an uncached file by full path** · Backblaze B2 via S3 · Linux FUSE

| Path through seven directories | [v1.75.2 + retry fix](https://github.com/ArchiveBox/rclone/commit/071991002a27cd84a4fe7263434d4e8017ff8c0d)<br>Single run | [v1.76.1-archivebox.4](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.4)<br>Median of 3 runs | Range | Speedup |
| --- | ---: | ---: | ---: | ---: |
| First file on a fresh mount · 32.2 KiB | 125.50 s | 1.28 s | 1.11–1.58 s | 98× |
| Four parent directories in common · 18.2 KiB | 117.46 s | 0.47 s | 0.43–0.67 s | 250× |
| One parent directory in common · 10.9 KiB | 37.08 s | 1.00 s | 0.96–1.18 s | 37× |

| [VFS cache scan](https://github.com/rclone/rclone/pull/10207)<br>10,000 files in 100 directories | `filepath.Walk` | `filepath.WalkDir` |
| --- | ---: | ---: |
| Time per scan · warm macOS filesystem | 25.35–26.34 ms | 9.97–10.39 ms |
| Memory allocated per scan | 5.11 MB | 2.53 MB |

- [Lookup cancellation](vfs/dir_context_test.go) — **145 µs** during an HTTP listing, **20 µs** waiting for a directory lock (median of 10 runs on macOS arm64).
- [S3 retry exhaustion](https://github.com/rclone/rclone/pull/10509) — **2 → 1** SDK calls per failed `GetObject` (connection refused, `--low-level-retries 2`).

[Upstream rclone](https://github.com/rclone/rclone) · [Documentation](https://rclone.org/docs/) · [ArchiveBox storage setup](https://github.com/ArchiveBox/ArchiveBox/wiki/Setting-Up-Storage#rclone) · [License](COPYING)
