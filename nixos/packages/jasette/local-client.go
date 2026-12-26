package main

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
)

const adresseLocale = "127.0.0.1:47800"

func lireReglagesLocaux(path string) (map[string]any, error) {
	data, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return map[string]any{}, nil
	}
	if err != nil {
		return nil, err
	}
	var settings map[string]any
	if err := json.Unmarshal(data, &settings); err != nil {
		return nil, err
	}
	if settings == nil {
		return nil, errors.New("desktop preferences must be a JSON object")
	}
	return settings, nil
}

// Reuse upstream certificate, token and atomic-write functions for local pairing.
func configurerClientLocal() error {
	_, fingerprint, err := chargerCertificat()
	if err != nil {
		return err
	}
	path := filepath.Join(dataDir(), "reglages.json")
	settings, err := lireReglagesLocaux(path)
	if err != nil {
		return err
	}
	server, _ := settings["serveur"].(map[string]any)
	token, _ := server["jeton"].(string)
	_, valid := authentifier(token)
	if !valid || server["adresse"] != adresseLocale || server["empreinte"] != fingerprint {
		token, name, err := nouvelAppareil("Jasette desktop (local)")
		if err != nil {
			return err
		}
		server = map[string]any{"adresse": adresseLocale, "empreinte": fingerprint, "jeton": token, "nom_appareil": name}
	}
	for _, name := range []string{"reglages.json", "reglages.json.bak"} {
		path := filepath.Join(dataDir(), name)
		preferences, err := lireReglagesLocaux(path)
		if err != nil {
			return err
		}
		preferences["mode_serveur"] = "client"
		preferences["serveur"] = server
		preferences["serveurs_annexes"] = []any{}
		preferences["cle_hebergee"] = nil
		preferences["adresse_hebergee"] = nil
		preferences["apercus_liens"] = false
		preferences["notes_musique"] = ""
		if _, present := preferences["langue"]; !present {
			preferences["langue"] = "en"
		}
		data, err := json.MarshalIndent(preferences, "", "  ")
		if err != nil {
			return err
		}
		if err := ecrireSecret(path, data); err != nil {
			return err
		}
	}
	if err := ecrireSecret(mcpPath(), []byte(`{"ouvert":false,"envoi":false}`)); err != nil {
		return err
	}
	return ecrireSecret(contextePath(), []byte(`{}`))
}
