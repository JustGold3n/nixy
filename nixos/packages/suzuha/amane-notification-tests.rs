use super::*;
use crate::{Bus, Value};
use std::time::SystemTime;

fn notification(has_default: bool, resident: bool) -> Notification {
    Notification {
        id: 0,
        app_name: "Test".into(),
        desktop_entry: String::new(),
        summary: String::new(),
        body: String::new(),
        icon: String::new(),
        image: String::new(),
        urgency: Urgency::Normal,
        actions: vec![Action { key: "reply".into(), label: "Reply".into() }],
        has_default,
        resident,
        transient: false,
        received: SystemTime::now(),
    }
}

#[test]
fn token_precedes_original_action_and_close() {
    let bus = Bus::session();
    let mut tokens = bus.signals("org.freedesktop.Notifications", "ActivationToken");
    let mut actions = bus.signals("org.freedesktop.Notifications", "ActionInvoked");
    let mut closed = bus.signals("org.freedesktop.Notifications", "NotificationClosed");
    let mut notifications = Notifications::new();
    let id = notifications.add(notification(true, false), 0);
    notifications.run_action(id, "default", Some("click-token"));
    assert!(notifications.list().is_empty());
    assert_eq!(tokens.next().unwrap().arguments(), &[Value::Number(id as f64), Value::Text("click-token".into())]);
    assert_eq!(actions.next().unwrap().arguments(), &[Value::Number(id as f64), Value::Text("default".into())]);
    assert_eq!(closed.next().unwrap().arguments()[0].number(), id as f64);
}

#[test]
fn resident_and_explicit_actions_keep_their_semantics_without_wayland() {
    let mut notifications = Notifications::new();
    let id = notifications.add(notification(false, true), 0);
    notifications.run_action(id, "reply", None);
    assert_eq!(notifications.list().len(), 1);
    notifications.run_action(id, "default", None);
    assert_eq!(notifications.list().len(), 1);
    notifications.list[0].resident = false;
    notifications.run_action(id, "not-an-action", None);
    assert_eq!(notifications.list().len(), 1);
    notifications.run_action(id, "reply", None);
    assert!(notifications.list().is_empty());
}

#[test]
fn desktop_fallback_accepts_ids_and_rejects_paths_and_commands() {
    for id in ["org.example.Chat", "thunderbird.desktop", "dev.vencord.Vesktop", "org.example-my_app"] {
        assert!(valid_desktop_entry(id));
    }
    for id in ["", "/tmp/app.desktop", "../app", "--help", "app;touch /tmp/file", "app\ncommand"] {
        assert!(!valid_desktop_entry(id));
    }
    let mut n = notification(false, false);
    assert!(!n.can_activate());
    n.desktop_entry = "org.example.Chat".into();
    assert!(n.can_activate());
}
