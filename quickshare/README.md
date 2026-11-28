# orizon-quickshared

Quick Share (Google Nearby Share) with Android phones for ORIZON.

A small background service on top of `rqs_lib`, the open-source Quick Share library of
[RQuickShare](https://github.com/Martichou/rquickshare) (GPL-3.0, v0.11.5). It owns the connection to phones and
talks to the desktop over the session D-Bus; the window for it is the **Quick Share** item of the ORIZON system
tray (`plasmoids/com.orizon.tray`), and incoming files are accepted from a desktop notification.

- Transfers go over Wi-Fi: the phone and the computer must be on the same network. Bluetooth is only used to
  notice a nearby phone that is sharing.
- No Google account, so there is no "contacts only" mode: visible to everyone, or hidden.
- TCP port 9300 (falls back to a free port when it is taken); phones find the computer by mDNS (UDP 5353).

D-Bus: name `org.orizon.QuickShare`, object `/org/orizon/QuickShare`, interface `org.orizon.QuickShare1`

| member | |
|---|---|
| `GetState() -> s` | JSON: visible, discovering, devices, transfers, history, download_dir |
| `StartDiscovery()` / `StopDiscovery()` | look for phones that are ready to receive |
| `SendFiles(device_id: s, files: as)` | |
| `SetVisible(b)` | |
| `Accept(id: s)` / `Reject(id: s)` / `Cancel(id: s)` | |

Try it: `busctl --user call org.orizon.QuickShare /org/orizon/QuickShare org.orizon.QuickShare1 GetState`

## Build

`vendor/orizon-quickshared` is built from this crate on Ubuntu 24.04 (amd64) with Rust 1.89; it needs glibc 2.34 or newer, so it also runs on Debian 12 (glibc 2.36)
(`apt install rustc-1.89 cargo-1.89 pkg-config libdbus-1-dev protobuf-compiler`):

    cargo build --release          # ./target/release/orizon-quickshared

If cargo's own git fetching fails behind a proxy, clone `rquickshare` (tag v0.11.5), `mdns-sd` (branch
`unsolicited`) and `sys_metrics` from github.com/Martichou by hand and point `rqs_lib` and its two git
dependencies at the local copies with `path = ...`.

License: GPL-3.0-only (see `LICENSE`), as `rqs_lib`.
