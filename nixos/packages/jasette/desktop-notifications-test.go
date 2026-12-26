package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"testing"
	"time"
)

func bureauEssai(t *testing.T) (*Serveur, *Pont, reglagesBureau, msgPush) {
	t.Helper()
	t.Setenv("JASETTE_DATA", t.TempDir())
	t.Setenv("JASETTE_DESKTOP_NOTIFICATIONS", "1")
	r := reglagesBureau{ModeServeur: "client", Langue: "en"}
	r.Serveur.Adresse, r.Serveur.Jeton = adresseLocale, "fixture-token"
	c := &Cache{listes: map[string]json.RawMessage{}, convs: map[string]*convCache{}}
	c.liste([]byte(`{"ev":"conversations","items":[{"id":"chat","name":"Fixture contact"}]}`), false)
	return &Serveur{clients: map[*Client]struct{}{}}, &Pont{svc: "messenger", cache: c}, r,
		msgPush{ID: "fixture-message", Conv: "chat", Text: "Hello", Time: time.Now().UnixMilli()}
}

func garderBureauEssai(t *testing.T, r reglagesBureau) {
	t.Helper()
	b, err := json.Marshal(r)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dataDir(), "reglages.json"), b, 0600); err != nil {
		t.Fatal(err)
	}
}

func trameBureauEssai(t *testing.T, m msgPush) []byte {
	t.Helper()
	b, err := json.Marshal(map[string]any{"ev": "message", "item": m})
	if err != nil {
		t.Fatal(err)
	}
	return b
}

func TestDesktopNotifiesOnlyWhileItsClientIsClosed(t *testing.T) {
	s, p, r, m := bureauEssai(t)
	garderBureauEssai(t, r)
	line := trameBureauEssai(t, m)
	if n := s.notificationBureau(p, line); n == nil || n.titre != "Fixture contact" || n.corps != "Hello" {
		t.Fatal("an incoming message must notify while the desktop is closed")
	}
	client := &Client{hachage: hacherJeton(r.Serveur.Jeton)}
	s.clients[client] = struct{}{}
	m.ID = "while-open"
	line = trameBureauEssai(t, m)
	if s.notificationBureau(p, line) != nil {
		t.Fatal("the open desktop handles its own notifications")
	}
	delete(s.clients, client)
	if s.notificationBureau(p, line) != nil {
		t.Fatal("an update from while the desktop was open must stay silent after closing it")
	}
	s.clients[&Client{hachage: hacherJeton("another-device")}] = struct{}{}
	m.ID = "while-closed"
	line = trameBureauEssai(t, m)
	if s.notificationBureau(p, line) == nil {
		t.Fatal("another device must not suppress notifications on this PC")
	}
	p.cache.message(line)
	if s.notificationBureau(p, line) != nil {
		t.Fatal("a replay, edit or reaction must not notify again")
	}
	clear(s.bureauVus)
	p.cache.page([]byte(`{"ev":"messages","conv":"chat","items":[{"id":"while-closed","conv":"chat"}]}`))
	if s.notificationBureau(p, line) != nil {
		t.Fatal("messages loaded from history must stay silent too")
	}
}

func TestDesktopNotificationPrivacyAndMessageFilters(t *testing.T) {
	cases := map[string]func(*Serveur, *Pont, *reglagesBureau, *msgPush){
		"disabled":       func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { no := false; r.Notifications = &no },
		"local private":  func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.Privees = []string{"m:chat"} },
		"server private": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { s.marques.Privees = []string{"m:chat"} },
		"local mute":     func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.Sourdine = map[string]int64{"m:chat": 0} },
		"server mute": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			s.marques.Sourdine = map[string]int64{"m:chat": 0}
		},
		"local spam": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.Spam = map[string]int64{"m:chat": 1} },
		"server spam": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			s.marques.Spam = map[string]int64{"m:chat": 1}
		},
		"local trash": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			r.Poubelle = map[string]int64{"m:chat": m.Time + 1}
		},
		"server trash": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			s.marques.Poubelle = map[string]int64{"m:chat": m.Time + 1}
		},
		"local promotion": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			r.GroupesAuto = map[string]string{"m:chat": "promos"}
		},
		"server promotion": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			s.marques.GroupesAuto = map[string]string{"m:chat": "promos"}
		},
		"channel": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			p.cache.liste([]byte(`{"ev":"conversations","items":[{"id":"chat","name":"Channel","large":true}]}`), false)
		},
		"own message": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { m.FromMe = true },
		"old message": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) {
			m.Time = time.Now().Add(-24 * time.Hour).UnixMilli()
		},
		"missing ID":           func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { m.ID = "" },
		"missing conversation": func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { m.Conv = "" },
		"missing token":        func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.Serveur.Jeton = "" },
		"different server":     func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.Serveur.Adresse = "example.org:47800" },
		"standalone mode":      func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { r.ModeServeur = "" },
		"unknown service":      func(s *Serveur, p *Pont, r *reglagesBureau, m *msgPush) { p.svc = "unknown" },
	}
	for name, change := range cases {
		t.Run(name, func(t *testing.T) {
			s, p, r, m := bureauEssai(t)
			change(s, p, &r, &m)
			garderBureauEssai(t, r)
			if s.notificationBureau(p, trameBureauEssai(t, m)) != nil {
				t.Fatal("excluded message must not produce a desktop notification")
			}
		})
	}
}

func TestDesktopNotificationPreviewAndInvalidSettings(t *testing.T) {
	s, p, r, m := bureauEssai(t)
	no := false
	r.Apercu = &no
	garderBureauEssai(t, r)
	line := trameBureauEssai(t, m)
	if n := s.notificationBureau(p, line); n == nil || n.corps != "New message" {
		t.Fatal("disabled previews must not expose message text")
	}
	if err := os.WriteFile(filepath.Join(dataDir(), "reglages.json"), []byte("not JSON"), 0600); err != nil {
		t.Fatal(err)
	}
	m.ID = "invalid-preferences"
	line = trameBureauEssai(t, m)
	if s.notificationBureau(p, line) != nil {
		t.Fatal("unreadable preferences must fail closed")
	}
	garderBureauEssai(t, r)
	t.Setenv("JASETTE_DESKTOP_NOTIFICATIONS", "")
	m.ID = "disabled-environment"
	line = trameBureauEssai(t, m)
	if s.notificationBureau(p, line) != nil {
		t.Fatal("desktop notifications are opt-in for this local server")
	}
}

func TestDesktopNotificationArgumentsAreLiteral(t *testing.T) {
	n := notificationBureau{"--urgency=critical", "<b>text</b> ;$(touch unwanted)"}
	args := n.arguments()
	separator := slices.Index(args, "--")
	if separator < 0 || len(args) != separator+3 || args[separator+1] != n.titre || args[separator+2] != n.corps || !slices.Contains(args, "string:desktop-entry:net.jasette.Jasette") {
		t.Fatal("message text must be plain arguments after --, with a fixed desktop entry")
	}
}
