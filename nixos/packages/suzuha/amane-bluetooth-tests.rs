use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, mpsc};

use zbus::zvariant::{OwnedObjectPath, OwnedValue};

use super::*;

type ManagedObjects = HashMap<OwnedObjectPath, HashMap<String, HashMap<String, OwnedValue>>>;

struct SlowBluez {
    block: Arc<AtomicBool>,
    entered: mpsc::Sender<()>,
    release: Mutex<mpsc::Receiver<()>>,
}

#[zbus::interface(name = "org.freedesktop.DBus.ObjectManager")]
impl SlowBluez {
    fn get_managed_objects(&self) -> ManagedObjects {
        if self.block.swap(false, Ordering::SeqCst) {
            self.entered.send(()).unwrap();
            self.release
                .lock()
                .unwrap()
                .recv_timeout(Duration::from_secs(5))
                .unwrap();
        }
        HashMap::new()
    }
}

#[test]
fn slow_bluez_does_not_block_ui_reads() {
    // Both bus addresses point at dbus-run-session's isolated test bus.
    let block = Arc::new(AtomicBool::new(false));
    let (entered, query_started) = mpsc::channel();
    let (release, released) = mpsc::channel();
    let _server = zbus::blocking::connection::Builder::session()
        .unwrap()
        .name(BLUEZ)
        .unwrap()
        .serve_at(
            "/",
            SlowBluez {
                block: block.clone(),
                entered,
                release: Mutex::new(released),
            },
        )
        .unwrap()
        .build()
        .unwrap();

    drop(Bluetooth::read());
    block.store(true, Ordering::SeqCst);
    let worker = thread::spawn(Bluetooth::refresh);
    query_started.recv_timeout(Duration::from_secs(3)).unwrap();

    let (sent, result) = mpsc::channel();
    let reader = thread::spawn(move || sent.send(Bluetooth::read().available()).unwrap());
    let observed = result.recv_timeout(Duration::from_millis(250));
    // Always release the fixture before asserting, including on regression.
    release.send(()).unwrap();
    worker.join().unwrap();
    reader.join().unwrap();
    assert_eq!(observed, Ok(false), "a D-Bus query held the UI state lock");
}
