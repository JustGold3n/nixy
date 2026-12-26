package main

import (
	"context"
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"time"
)

type reglagesBureau struct {
	Notifications *bool             `json:"notifications"`
	Apercu        *bool             `json:"apercu"`
	Langue        string            `json:"langue"`
	ModeServeur   string            `json:"mode_serveur"`
	Privees       []string          `json:"privees"`
	Sourdine      map[string]int64  `json:"sourdine"`
	Spam          map[string]int64  `json:"spam"`
	Poubelle      map[string]int64  `json:"poubelle"`
	GroupesAuto   map[string]string `json:"groupes_auto"`
	Serveur       struct {
		Adresse string `json:"adresse"`
		Jeton   string `json:"jeton"`
	} `json:"serveur"`
}

type notificationBureau struct{ titre, corps string }

// Called before the cache accepts the event, under s.mu, like iOS push.
func (s *Serveur) notificationBureau(pont *Pont, ligne []byte) *notificationBureau {
	if os.Getenv("JASETTE_DESKTOP_NOTIFICATIONS") != "1" {
		return nil
	}
	var ev struct {
		Ev   string  `json:"ev"`
		Item msgPush `json:"item"`
	}
	if json.Unmarshal(ligne, &ev) != nil || ev.Ev != "message" || ev.Item.ID == "" || ev.Item.Conv == "" || ev.Item.FromMe {
		return nil
	}
	prefixe, ok := prefixeService[pont.svc]
	if !ok {
		return nil
	}
	key := pont.svc + "\x00" + ev.Item.Conv + "\x00" + ev.Item.ID
	if s.bureauVus[key] {
		return nil
	}
	if s.bureauVus == nil {
		s.bureauVus = map[string]bool{}
	}
	s.bureauVus[key] = true
	s.bureauOrdre = append(s.bureauOrdre, key)
	if len(s.bureauOrdre) > apnsVusMax {
		delete(s.bureauVus, s.bureauOrdre[0])
		s.bureauOrdre = s.bureauOrdre[1:]
	}
	if pont.cache.connait(ev.Item.Conv, ev.Item.ID) {
		return nil
	}
	data, err := os.ReadFile(filepath.Join(dataDir(), "reglages.json"))
	var r reglagesBureau
	if err != nil || json.Unmarshal(data, &r) != nil || r.ModeServeur != "client" || r.Serveur.Adresse != adresseLocale || r.Serveur.Jeton == "" {
		return nil
	}
	if (r.Notifications != nil && !*r.Notifications) || s.brancheVerrouille(hacherJeton(r.Serveur.Jeton)) {
		return nil
	}
	conv := prefixe + ev.Item.Conv
	info := pont.cache.infoConv(ev.Item.Conv)
	local := Marques{Privees: r.Privees, Sourdine: r.Sourdine, Spam: r.Spam, Poubelle: r.Poubelle}
	now := time.Now()
	if raisonSansPush(&s.marques, conv, ev.Item, info, now) != "" || raisonSansPush(&local, conv, ev.Item, info, now) != "" || r.GroupesAuto[conv] == "promos" || s.marques.GroupesAuto[conv] == "promos" {
		return nil
	}
	if contact := s.marques.ContactsPerso[conv]; contact.Nom != "" {
		info.Nom = contact.Nom
	}
	titre, corps := textesPush(pont.svc, ev.Item, info, r.Langue)
	if r.Apercu != nil && !*r.Apercu {
		corps = "Nouveau message"
		if r.Langue == "en" {
			corps = "New message"
		}
	}
	return &notificationBureau{titre, corps}
}

func (n notificationBureau) arguments() []string {
	// Suzuha uses the desktop entry to open Jasette when the banner is clicked.
	return []string{"-a", "Jasette", "-i", "net.jasette.Jasette", "-h", "string:desktop-entry:net.jasette.Jasette", "--", n.titre, n.corps}
}

func (s *Serveur) notifierBureau(pont *Pont, ligne []byte) {
	n := s.notificationBureau(pont, ligne)
	if n == nil {
		return
	}
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		if exec.CommandContext(ctx, "notify-send", n.arguments()...).Run() != nil {
			logf("desktop notification could not be delivered")
		}
	}()
}
