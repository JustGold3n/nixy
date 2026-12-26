package main

import (
	"errors"
	"strings"
)

// Validate the cached target before making any request to the platform.
func validateEdit(cmd Cmd, m *Message) (string, error) {
	text := strings.TrimSpace(cmd.Text)
	if text == "" {
		return "", errors.New("The edited message cannot be empty")
	}
	if m == nil || cmd.ID == "" || cmd.Conv == "" || m.ID != cmd.ID || m.Conv != cmd.Conv {
		return "", errors.New("Message not found in this conversation")
	}
	if !m.FromMe || m.Kind == "admin" || m.System != "" || strings.HasPrefix(m.ID, "tmp_") || m.ID == m.TmpID {
		return "", errors.New("Only your own sent messages can be edited")
	}
	if m.Text == "" || len(m.Attachments) != 0 {
		return "", errors.New("Only text messages can be edited here")
	}
	return text, nil
}

func editError(cmd Cmd, err error) {
	emit("error", map[string]any{"where": "edit", "text": err.Error(), "conv": cmd.Conv, "id": cmd.ID})
}
