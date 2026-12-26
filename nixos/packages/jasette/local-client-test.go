package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLocalDesktopPairing(t *testing.T) {
	directory := t.TempDir()
	t.Setenv("JASETTE_DATA", directory)
	path := filepath.Join(directory, "reglages.json")
	if err := os.WriteFile(path, []byte(`{"langue":"fr","head":["chat-1"]}`), 0600); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 2; i++ {
		if err := configurerClientLocal(); err != nil {
			t.Fatal(err)
		}
	}
	settings, err := lireReglagesLocaux(path)
	if err != nil {
		t.Fatal(err)
	}
	server := settings["serveur"].(map[string]any)
	token := server["jeton"].(string)
	if _, ok := authentifier(token); !ok || server["adresse"] != adresseLocale || settings["mode_serveur"] != "client" {
		t.Fatal("local desktop must authenticate to the loopback server")
	}
	devices, err := lireAppareils()
	if err != nil || len(devices) != 1 || devices[0].Hachage == token {
		t.Fatal("pairing must be reused and only a token hash stored on the server")
	}
	if settings["langue"] != "fr" || len(settings["head"].([]any)) != 1 || settings["apercus_liens"] != false {
		t.Fatal("local settings must preserve preferences and disable link previews")
	}
	if lireConfigMCP().Ouvert || lireConfigMCP().Envoi || lireConfigContexte().Cle != "" {
		t.Fatal("MCP and AI must stay disabled")
	}
	info, err := os.Stat(path)
	if err != nil || info.Mode().Perm() != 0600 {
		t.Fatal("desktop token must be private")
	}
	if err := os.WriteFile(path, []byte("invalid JSON"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := configurerClientLocal(); err == nil {
		t.Fatal("invalid preferences must stop setup rather than activate another server")
	}
}
