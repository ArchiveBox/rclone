<p align="center">
  <a href="https://archivebox.io"><img src="https://archivebox.io/icon.png" height="64" alt="ArchiveBox"></a>
  &nbsp;&nbsp;&nbsp;
  <a href="https://rclone.org"><img src="graphics/logo/logo_symbol/logo_symbol_color_128px.png" height="64" alt="rclone"></a>
</p>

<h1 align="center">rclone for ArchiveBox</h1>

<p align="center">
  Faster access to individual files on large S3 and Backblaze B2 mounts.
</p>

<p align="center">
  <a href="#install">Install</a> &nbsp; · &nbsp;
  <a href="#mount">Mount</a> &nbsp; · &nbsp;
  <a href="#patches">Patches</a> &nbsp; · &nbsp;
  <a href="#benchmarks">Benchmarks</a>
</p>

[ArchiveBox](https://archivebox.io) saves web pages as HTML, screenshots, PDFs and other files.
[rclone](https://rclone.org) lets ArchiveBox read those files from cloud storage through a local directory.

**Opening one screenshot can mean listing thousands of domains.** ArchiveBox groups snapshots by date and domain.
Even when ArchiveBox knows the full path, rclone may list every domain archived that day before it opens the file.
Other requests for the same directory wait behind that listing.

We forked rclone so a mount can **look up a known path directly**. With `--s3-directory-lookup`, one matching
object key usually confirms that a directory exists. Browsing the directory still returns the full listing.

If your application also opens known paths in large directories, adapt the [lookup pattern](#mount) to your layout.
You can use the fork without ArchiveBox.

## Install

**Linux x86-64** · [v1.76.1-archivebox.3](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.3) · Pre-release

Install FUSE 3 and check that your user can access `/dev/fuse`. The commands below install
`archivebox-rclone` alongside your existing `rclone`.

```sh
(
    set -eu
    base=https://github.com/ArchiveBox/rclone/releases/download/v1.76.1-archivebox.3
    tmp=$(mktemp -d)
    trap 'rm -f "$tmp/rclone-linux-amd64" "$tmp/SHA256SUMS" && rmdir "$tmp"' EXIT
    cd "$tmp"
    curl -fLO "$base/rclone-linux-amd64"
    curl -fLO "$base/SHA256SUMS"
    sha256sum -c SHA256SUMS
    install -Dm755 rclone-linux-amd64 "$HOME/.local/bin/archivebox-rclone"
)
export PATH="$HOME/.local/bin:$PATH"
archivebox-rclone version
```

<details>
<summary>Build from source with Go 1.26</summary>

```sh
git clone --depth 1 --branch v1.76.1-archivebox.3 https://github.com/ArchiveBox/rclone.git
cd rclone
mkdir -p "$HOME/.local/bin"
go build -trimpath -ldflags="-X github.com/rclone/rclone/fs.Version=v1.76.1-archivebox.3" -o "$HOME/.local/bin/archivebox-rclone" .
export PATH="$HOME/.local/bin:$PATH"
archivebox-rclone version
```

</details>

## Mount

Use `archivebox-rclone config` to create an [S3 remote](https://rclone.org/s3/) named `archive`.
For Backblaze B2, use the bucket's S3 endpoint.

**Start read-only.** Replace `BUCKET/archive` with the prefix that contains `users/`.
The pattern below matches ArchiveBox directories down to the snapshot ID.

```sh
mkdir -p "$HOME/archivebox-mount"
archivebox-rclone mount archive:BUCKET/archive "$HOME/archivebox-mount" \
    --read-only --vfs-links --vfs-cache-mode full --dir-cache-time 1h \
    --s3-directory-lookup '^users(/[^/]+(/(snapshots|crawls)(/[0-9]{8}(/[^/]+(/[0-9a-f-]{32,36})?)?)?)?)?$'
```

Only enable directory lookup on stores that list keys in lexicographic order.
To keep the pattern across mounts, set `directory_lookup` in the S3 remote's configuration.
Omit both the flag and the setting to use standard listings.

- **Try it** — Open a saved file under `~/archivebox-mount` in another terminal. Press Ctrl-C to unmount.
- **Enable captures** — Stop ArchiveBox and let uploads finish before switching mounts. Set [VFS cache limits](https://rclone.org/commands/rclone_mount/#vfs-file-caching) for your disk and remove `--read-only`.
- **Docker** — Mount the archive at [`/data/archive`](https://github.com/ArchiveBox/ArchiveBox/wiki/Setting-Up-Storage#rclone) and keep SQLite on local disk. If you use a managed Docker volume plugin, install the fork inside the plugin too.

## Patches

The [ArchiveBox build](https://github.com/ArchiveBox/rclone/releases/tag/v1.76.1-archivebox.3) includes all eight changes proposed upstream and the additional patches below.
[Compare with rclone v1.76.1](https://github.com/ArchiveBox/rclone/compare/90b51bb9bccc1df9ab0edb9524b30345315ab00b...v1.76.1-archivebox.3)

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

| ArchiveBox patch | What changes |
| --- | --- |
| [S3 directory lookup](https://github.com/ArchiveBox/rclone/commit/448b767dd9a1f3ca70306857ea496ef223d26506) | Checks a directory prefix with a single matching key. |
| [Shared prefixes](https://github.com/ArchiveBox/rclone/commit/e2dc3b51d) | Checks the exact directory and symlink when a sibling like `site.com.au` sorts before `site.com/`. |
| [VFS statistics](https://github.com/ArchiveBox/rclone/commit/b09a32728) | Keeps other paths accessible while `vfs/stats` waits on a slow directory. |
| [FUSE cancellation](https://github.com/ArchiveBox/rclone/commit/b6117626a) | Lets interrupted lookups stop waiting for metadata and cache locks. |
| [Cached ranges](https://github.com/ArchiveBox/rclone/commit/29f7e5950) | Returns cached bytes as soon as another downloader has filled the requested range. |
| [S3 file size](https://github.com/ArchiveBox/rclone/commit/2b0c0691f06e585c27d6ba89cc358e97fa44c682) | Synchronizes size updates with concurrent reads of cached ranges. |
| [Docker build](https://github.com/ArchiveBox/rclone/commit/b856bc3af) | Keeps temporary build files outside the source tree. |

## Benchmarks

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
