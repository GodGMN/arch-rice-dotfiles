// Chromium truncates non-BMP virtual keysyms. Paste the complete grapheme in
// one operation, keeping the previous clipboard (including images/HTML) in RAM.
use paste::{ClipboardType::Regular, Seat::Unspecified};
use std::fs::File;
use std::io::Read;
use std::path::PathBuf;
use std::process::Command;
use std::thread;
use std::time::Duration;
use wl_clipboard_rs::{copy, paste};

type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

fn source(mime: String, data: Vec<u8>) -> copy::MimeSource {
    copy::MimeSource {
        mime_type: copy::MimeType::Specific(mime),
        source: copy::Source::Bytes(data.into_boxed_slice()),
    }
}

fn formats() -> Result<Vec<String>> {
    match paste::get_mime_types_ordered(Regular, Unspecified) {
        Ok(types) => Ok(types),
        Err(paste::Error::ClipboardEmpty) => Ok(vec![]),
        Err(e) => Err(e.into()),
    }
}

fn snapshot() -> Result<Vec<copy::MimeSource>> {
    let mut result = Vec::new();
    let mut remaining = 64 * 1024 * 1024; // same limit as wl-clip-persist
    let types = formats()?;
    for mime in &types {
        let (reader, _) =
            paste::get_contents(Regular, Unspecified, paste::MimeType::Specific(mime))?;
        let mut bytes = vec![];
        reader.take(remaining + 1).read_to_end(&mut bytes)?;
        remaining = remaining
            .checked_sub(bytes.len() as u64)
            .ok_or("clipboard too large")?;
        result.push(source(mime.clone(), bytes));
    }
    if types != formats()? {
        return Err("clipboard changed".into());
    }
    Ok(result)
}

fn restore(saved: Vec<copy::MimeSource>, lock: File) -> Result<()> {
    if saved.is_empty() {
        copy::clear(copy::ClipboardType::Regular, copy::Seat::All)?;
    } else {
        // Serve until wl-clip-persist (or a new copy) takes ownership.
        let mut opts = copy::Options::new();
        opts.foreground(true).omit_additional_text_mime_types(true);
        let selection = opts.prepare_copy_multi(saved)?;
        drop(lock);
        selection.serve()?;
    }
    Ok(())
}

fn paste_to(address: &str) -> Result<()> {
    // Look up and address the original window inside one compositor call.
    // The pointer can be over a different tile by the time the picker closes.
    let lua = format!(
        r#"
        local w = hl.get_window("address:{address}")
        if w and w.mapped and w.workspace and w.workspace.visible then
            local terminal = ({{ kitty=true, foot=true, alacritty=true, wezterm=true,
                ["com.mitchellh.ghostty"]=true, ["org.wezfurlong.wezterm"]=true,
                ["org.kde.konsole"]=true }})[w.class:lower()]
            hl.dispatch(hl.dsp.send_shortcut({{ window=w, mods=terminal and "CTRL SHIFT" or "CTRL", key="v" }}))
        end"#
    );
    let response = Command::new("hyprctl").args(["eval", &lua]).output()?;
    if !response.status.success() || response.stdout.trim_ascii() != b"ok" {
        return Err("paste dispatch failed".into());
    }
    Ok(())
}

fn main() -> Result<()> {
    let mut args = std::env::args().skip(1);
    let address = args.next().ok_or("missing address")?;
    let text = args.next().ok_or("missing emoji")?;
    let hex = address.strip_prefix("0x").ok_or("bad address")?;
    if hex.is_empty() || !hex.bytes().all(|c| c.is_ascii_hexdigit()) {
        return Err("bad address".into());
    }
    // Two quick selections mustn't save each other's transient clipboard.
    let runtime = PathBuf::from(std::env::var_os("XDG_RUNTIME_DIR").ok_or("no runtime dir")?);
    let lock = File::create(runtime.join("emoji-insert.lock"))?;
    lock.lock()?;
    // Wait for the layer to release keyboard focus. Bound the snapshot time
    // so an unresponsive source cannot cause a late paste after the user moves on.
    thread::sleep(Duration::from_millis(45));
    let (tx, rx) = std::sync::mpsc::channel();
    thread::spawn(move || {
        let _ = tx.send(snapshot().map_err(|e| e.to_string()));
    });
    let saved = rx.recv_timeout(Duration::from_millis(500))??;
    // A different copy, even of identical text, must win over restoration.
    let marker = format!("application/x-qs-emoji-{}", std::process::id());
    copy::Options::new().copy_multi(vec![
        source("text/plain;charset=utf-8".into(), text.into_bytes()),
        source(marker.clone(), vec![1]),
    ])?;
    if !formats()?.contains(&marker) {
        return Ok(());
    }
    let status = paste_to(&address);
    thread::sleep(Duration::from_millis(200));
    if formats()?.contains(&marker) {
        restore(saved, lock)?;
    }
    status
}
