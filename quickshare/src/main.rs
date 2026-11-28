//! orizon-quickshared — Quick Share for ORIZON.
//!
//! A small background service on top of `rqs_lib` (the open-source Quick Share code of RQuickShare).
//! It owns the connection to the phones and speaks D-Bus to the desktop:
//!
//!   bus name  org.orizon.QuickShare        object  /org/orizon/QuickShare
//!   interface org.orizon.QuickShare1
//!
//!     GetState() -> s                  JSON: visible, discovering, devices, transfers, history, download_dir
//!     StartDiscovery() / StopDiscovery()
//!     SendFiles(device_id: s, files: as)
//!     SetVisible(visible: b)           visible to everyone / hidden (there is no "contacts only": no Google account)
//!     Accept(id: s) / Reject(id: s) / Cancel(id: s)
//!
//! Incoming transfers also raise a desktop notification with Accept / Decline buttons, so receiving works
//! even when no window is open. Transfers go over Wi-Fi (both devices on the same network); Bluetooth is only
//! used to notice a nearby phone that is sharing.

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

use anyhow::Result;
use futures_util::StreamExt;
use rqs_lib::channel::{ChannelAction, ChannelDirection, ChannelMessage, TransferType};
use rqs_lib::{EndpointInfo, OutboundPayload, SendInfo, State, Visibility, RQS};
use serde::{Deserialize, Serialize};
use tokio::sync::{broadcast, mpsc, Mutex};
use zbus::zvariant::Value;
use zbus::{connection::Builder, interface, Connection};

const BUS_NAME: &str = "org.orizon.QuickShare";
const OBJECT_PATH: &str = "/org/orizon/QuickShare";
const HISTORY_LEN: usize = 12;
const FIXED_PORT: u32 = 9300;

#[derive(Serialize, Clone, Debug)]
struct Device {
    id: String,
    name: String,
    addr: String,
    kind: String,
}

#[derive(Serialize, Clone, Debug)]
struct Transfer {
    id: String,
    direction: String, // "in" | "out"
    state: String,
    peer: String,
    files: Vec<String>,
    text: String,
    pin: String,
    total: u64,
    done: u64,
    updated: u64,
}

#[derive(Default)]
struct Inner {
    visible: bool,
    discovering: bool,
    devices: HashMap<String, Device>,
    transfers: HashMap<String, Transfer>,
    history: Vec<Transfer>,
    // desktop notification id -> transfer id (consent requests)
    notifications: HashMap<u32, String>,
    download_dir: String,
}

#[derive(Serialize, Deserialize)]
struct Config {
    visible: bool,
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

fn ru() -> bool {
    ["LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE"]
        .iter()
        .filter_map(|v| std::env::var(v).ok())
        .find(|v| !v.is_empty() && v != "C")
        .map(|v| v.starts_with("ru"))
        .unwrap_or(false)
}

fn tr(rus: &'static str, eng: &'static str) -> &'static str {
    if ru() { rus } else { eng }
}

fn config_path() -> PathBuf {
    let base = std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_else(|| PathBuf::from("."));
    base.join("orizon").join("quickshare.json")
}

fn load_config() -> Config {
    std::fs::read_to_string(config_path())
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or(Config { visible: true })
}

fn save_config(c: &Config) {
    let p = config_path();
    if let Some(dir) = p.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    if let Ok(s) = serde_json::to_string(c) {
        let _ = std::fs::write(p, s);
    }
}

fn default_download_dir() -> String {
    // the same place the library saves to when nothing is set: the user's Downloads folder
    let home = std::env::var("HOME").unwrap_or_default();
    let xdg = std::fs::read_to_string(format!("{home}/.config/user-dirs.dirs")).unwrap_or_default();
    for line in xdg.lines() {
        if let Some(v) = line.strip_prefix("XDG_DOWNLOAD_DIR=") {
            return v.trim().trim_matches('"').replace("$HOME", &home);
        }
    }
    format!("{home}/Downloads")
}

struct Service {
    inner: Arc<Mutex<Inner>>,
    rqs: Arc<Mutex<RQS>>,
    send_tx: mpsc::Sender<SendInfo>,
    msg_tx: broadcast::Sender<ChannelMessage>,
    disc_tx: broadcast::Sender<EndpointInfo>,
}

impl Service {
    fn act(&self, id: String, action: ChannelAction) -> zbus::fdo::Result<()> {
        self.msg_tx
            .send(ChannelMessage {
                id,
                direction: ChannelDirection::FrontToLib,
                action: Some(action),
                ..Default::default()
            })
            .map(|_| ())
            .map_err(|e| zbus::fdo::Error::Failed(e.to_string()))
    }
}

#[interface(name = "org.orizon.QuickShare1")]
impl Service {
    async fn get_state(&self) -> String {
        let g = self.inner.lock().await;
        let mut devices: Vec<&Device> = g.devices.values().collect();
        devices.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()));
        let mut transfers: Vec<&Transfer> = g.transfers.values().collect();
        transfers.sort_by_key(|t| t.updated);
        serde_json::json!({
            "visible": g.visible,
            "discovering": g.discovering,
            "devices": devices,
            "transfers": transfers,
            "history": g.history,
            "download_dir": g.download_dir,
        })
        .to_string()
    }

    async fn start_discovery(&self) -> zbus::fdo::Result<()> {
        let mut g = self.inner.lock().await;
        if g.discovering {
            return Ok(());
        }
        self.rqs
            .lock()
            .await
            .discovery(self.disc_tx.clone())
            .map_err(|e| zbus::fdo::Error::Failed(e.to_string()))?;
        g.discovering = true;
        Ok(())
    }

    async fn stop_discovery(&self) {
        let mut g = self.inner.lock().await;
        if g.discovering {
            self.rqs.lock().await.stop_discovery();
            g.discovering = false;
        }
        g.devices.clear();
    }

    async fn send_files(&self, device_id: String, files: Vec<String>) -> zbus::fdo::Result<()> {
        let dev = {
            let g = self.inner.lock().await;
            g.devices.get(&device_id).cloned()
        }
        .ok_or_else(|| zbus::fdo::Error::InvalidArgs("unknown device (is the search running?)".into()))?;
        let files: Vec<String> = files
            .into_iter()
            .map(|f| f.strip_prefix("file://").map(|s| s.to_string()).unwrap_or(f))
            .filter(|f| std::path::Path::new(f).is_file())
            .collect();
        if files.is_empty() {
            return Err(zbus::fdo::Error::InvalidArgs("no files to send".into()));
        }
        self.send_tx
            .send(SendInfo {
                id: dev.id.clone(),
                name: dev.name.clone(),
                addr: dev.addr.clone(),
                ob: OutboundPayload::Files(files),
            })
            .await
            .map_err(|e| zbus::fdo::Error::Failed(e.to_string()))
    }

    async fn set_visible(&self, visible: bool) {
        self.rqs.lock().await.change_visibility(if visible {
            Visibility::Visible
        } else {
            Visibility::Invisible
        });
        self.inner.lock().await.visible = visible;
        save_config(&Config { visible });
    }

    async fn accept(&self, id: String) -> zbus::fdo::Result<()> {
        self.act(id, ChannelAction::AcceptTransfer)
    }

    async fn reject(&self, id: String) -> zbus::fdo::Result<()> {
        self.act(id, ChannelAction::RejectTransfer)
    }

    async fn cancel(&self, id: String) -> zbus::fdo::Result<()> {
        self.act(id, ChannelAction::CancelTransfer)
    }
}

async fn notify(
    conn: &Connection,
    summary: &str,
    body: &str,
    actions: Vec<&str>,
    timeout_ms: i32,
) -> Option<u32> {
    let proxy = zbus::Proxy::new(
        conn,
        "org.freedesktop.Notifications",
        "/org/freedesktop/Notifications",
        "org.freedesktop.Notifications",
    )
    .await
    .ok()?;
    let hints: HashMap<&str, Value> = HashMap::new();
    let reply = proxy
        .call_method(
            "Notify",
            &("Quick Share", 0u32, "orizon-quickshare", summary, body, actions, hints, timeout_ms),
        )
        .await
        .ok()?;
    reply.body().deserialize::<u32>().ok()
}

fn is_final(s: &State) -> bool {
    matches!(s, State::Finished | State::Rejected | State::Cancelled | State::Disconnected)
}

async fn handle_message(inner: &Arc<Mutex<Inner>>, conn: &Connection, m: ChannelMessage) {
    if m.direction != ChannelDirection::LibToFront {
        return;
    }
    let state = m.state.clone().unwrap_or_default();
    let direction = match m.rtype {
        Some(TransferType::Inbound) => "in",
        Some(TransferType::Outbound) => "out",
        None => return,
    };

    // update the transfer
    let (transfer, notify_consent, finished_in) = {
        let mut g = inner.lock().await;
        let entry = g.transfers.entry(m.id.clone()).or_insert_with(|| Transfer {
            id: m.id.clone(),
            direction: direction.into(),
            state: String::new(),
            peer: String::new(),
            files: vec![],
            text: String::new(),
            pin: String::new(),
            total: 0,
            done: 0,
            updated: now(),
        });
        entry.state = format!("{:?}", state);
        entry.updated = now();
        if let Some(meta) = &m.meta {
            if let Some(src) = &meta.source {
                entry.peer = src.name.clone();
            }
            if let Some(dst) = &meta.destination {
                if entry.peer.is_empty() {
                    entry.peer = dst.clone();
                }
            }
            if let Some(f) = &meta.files {
                entry.files = f.clone();
            }
            if let Some(t) = meta.text_description.as_ref().or(meta.text_payload.as_ref()) {
                entry.text = t.clone();
            }
            if let Some(p) = &meta.pin_code {
                entry.pin = p.clone();
            }
            entry.total = meta.total_bytes;
            entry.done = meta.ack_bytes;
        }
        let snapshot = entry.clone();
        let consent = direction == "in" && state == State::WaitingForUserConsent;
        let fin_in = direction == "in" && state == State::Finished;
        if is_final(&state) {
            g.transfers.remove(&m.id);
            g.history.insert(0, snapshot.clone());
            g.history.truncate(HISTORY_LEN);
        }
        (snapshot, consent, fin_in)
    };

    if notify_consent {
        let what = if !transfer.files.is_empty() {
            format!("{}: {}", tr("Файлы", "Files"), transfer.files.join(", "))
        } else if !transfer.text.is_empty() {
            transfer.text.clone()
        } else {
            String::new()
        };
        let who = if transfer.peer.is_empty() { tr("Устройство", "A device").to_string() } else { transfer.peer.clone() };
        let summary = format!("{} {}", who, tr("хочет поделиться с вами", "wants to share with you"));
        let pin = if transfer.pin.is_empty() { String::new() } else { format!("\n{} {}", tr("Код:", "Code:"), transfer.pin) };
        let body = format!("{what}{pin}");
        let accept = tr("Принять", "Accept");
        let decline = tr("Отклонить", "Decline");
        if let Some(nid) = notify(conn, &summary, &body, vec!["accept", accept, "reject", decline], 60_000).await {
            inner.lock().await.notifications.insert(nid, transfer.id.clone());
        }
    }
    if finished_in {
        let dir = inner.lock().await.download_dir.clone();
        let what = if transfer.files.is_empty() { transfer.text.clone() } else { transfer.files.join(", ") };
        let summary = tr("Получено через Quick Share", "Received with Quick Share");
        let body = if transfer.files.is_empty() { what } else { format!("{what}\n{dir}") };
        let _ = notify(conn, summary, &body, vec![], 8_000).await;
    }
}

#[tokio::main]
async fn main() -> Result<()> {
    if std::env::var("RUST_LOG").is_err() {
        std::env::set_var("RUST_LOG", "warn,orizon_quickshared=info,rqs_lib=warn,mdns_sd=error,polling=error,neli=error,bluez_async=error");
    }
    tracing_subscriber::fmt::init();

    let cfg = load_config();
    let download_dir = std::env::var("ORIZON_QS_DOWNLOADS").unwrap_or_else(|_| default_download_dir());

    // A fixed TCP port (9300) lets a firewall rule be written for it; if it is taken (a second session),
    // any free port will do.
    let visibility = if cfg.visible { Visibility::Visible } else { Visibility::Invisible };
    let mut rqs = RQS::new(visibility, Some(FIXED_PORT), Some(PathBuf::from(&download_dir)));
    let send_tx = match rqs.run().await {
        Ok((tx, _ble_rx)) => tx,
        Err(e) => {
            log::warn!("port {FIXED_PORT} is not available ({e}), using a free one");
            rqs = RQS::new(visibility, None, Some(PathBuf::from(&download_dir)));
            rqs.run().await?.0
        }
    };
    let msg_tx = rqs.message_sender.clone();
    let (disc_tx, _) = broadcast::channel::<EndpointInfo>(32);

    let inner = Arc::new(Mutex::new(Inner {
        visible: cfg.visible,
        download_dir,
        ..Default::default()
    }));
    let rqs = Arc::new(Mutex::new(rqs));

    let service = Service {
        inner: inner.clone(),
        rqs: rqs.clone(),
        send_tx,
        msg_tx: msg_tx.clone(),
        disc_tx: disc_tx.clone(),
    };
    let conn = Builder::session()?
        .name(BUS_NAME)?
        .serve_at(OBJECT_PATH, service)?
        .build()
        .await?;
    log::info!("serving {BUS_NAME} on the session bus");

    // nearby devices
    {
        let inner = inner.clone();
        let mut rx = disc_tx.subscribe();
        tokio::spawn(async move {
            loop {
                match rx.recv().await {
                    Ok(e) => {
                        let mut g = inner.lock().await;
                        if e.present == Some(false) {
                            g.devices.remove(&e.id);
                        } else if let (Some(name), Some(ip), Some(port)) = (e.name.clone(), e.ip.clone(), e.port.clone()) {
                            g.devices.insert(
                                e.id.clone(),
                                Device {
                                    id: e.id.clone(),
                                    name,
                                    addr: format!("{ip}:{port}"),
                                    kind: e.rtype.as_ref().map(|t| format!("{:?}", t)).unwrap_or_default(),
                                },
                            );
                        }
                    }
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(_) => break,
                }
            }
        });
    }

    // transfers (progress, consent requests)
    {
        let inner = inner.clone();
        let conn = conn.clone();
        let mut rx = msg_tx.subscribe();
        tokio::spawn(async move {
            loop {
                match rx.recv().await {
                    Ok(m) => handle_message(&inner, &conn, m).await,
                    Err(broadcast::error::RecvError::Lagged(_)) => continue,
                    Err(_) => break,
                }
            }
        });
    }

    // the Accept / Decline buttons of the notification
    {
        let inner = inner.clone();
        let conn2 = conn.clone();
        let msg_tx = msg_tx.clone();
        tokio::spawn(async move {
            let proxy = match zbus::Proxy::new(
                &conn2,
                "org.freedesktop.Notifications",
                "/org/freedesktop/Notifications",
                "org.freedesktop.Notifications",
            )
            .await
            {
                Ok(p) => p,
                Err(e) => {
                    log::warn!("notifications unavailable: {e}");
                    return;
                }
            };
            let mut stream = match proxy.receive_signal("ActionInvoked").await {
                Ok(s) => s,
                Err(e) => {
                    log::warn!("cannot listen for notification actions: {e}");
                    return;
                }
            };
            while let Some(msg) = stream.next().await {
                let Ok((nid, action)) = msg.body().deserialize::<(u32, String)>() else { continue };
                let tid = inner.lock().await.notifications.remove(&nid);
                if let Some(id) = tid {
                    let act = match action.as_str() {
                        "accept" => ChannelAction::AcceptTransfer,
                        "reject" => ChannelAction::RejectTransfer,
                        _ => continue,
                    };
                    let _ = msg_tx.send(ChannelMessage {
                        id,
                        direction: ChannelDirection::FrontToLib,
                        action: Some(act),
                        ..Default::default()
                    });
                }
            }
        });
    }

    // run until the session ends
    let mut term = tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())?;
    tokio::select! {
        _ = tokio::signal::ctrl_c() => {}
        _ = term.recv() => {}
    }
    log::info!("stopping");
    rqs.lock().await.stop().await;
    Ok(())
}
