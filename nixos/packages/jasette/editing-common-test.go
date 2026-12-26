package main

import "testing"

func TestValidateEdit(t *testing.T) {
	cmd := Cmd{ID: "sent", Conv: "conversation", Text: "  corrected\nmessage  "}
	valid := Message{ID: cmd.ID, Conv: cmd.Conv, Text: "original", FromMe: true}
	text, err := validateEdit(cmd, &valid)
	if err != nil || text != "corrected\nmessage" {
		t.Fatalf("valid edit: %q, %v", text, err)
	}
	tests := map[string]func(*Cmd, *Message){
		"empty":              func(c *Cmd, m *Message) { c.Text = " \n " },
		"wrong conversation": func(c *Cmd, m *Message) { c.Conv = "other" },
		"wrong message":      func(c *Cmd, m *Message) { c.ID = "other" },
		"incoming":           func(c *Cmd, m *Message) { m.FromMe = false },
		"pending":            func(c *Cmd, m *Message) { m.TmpID = m.ID },
		"temporary":          func(c *Cmd, m *Message) { c.ID = "tmp_1"; m.ID = c.ID },
		"system":             func(c *Cmd, m *Message) { m.Kind = "admin" },
		"no text":            func(c *Cmd, m *Message) { m.Text = "" },
		"attachment":         func(c *Cmd, m *Message) { m.Attachments = []Attachment{{}} },
	}
	for name, mutate := range tests {
		t.Run(name, func(t *testing.T) {
			c, m := cmd, valid
			mutate(&c, &m)
			if _, err := validateEdit(c, &m); err == nil {
				t.Fatal("invalid edit accepted")
			}
		})
	}
	if _, err := validateEdit(cmd, nil); err == nil {
		t.Fatal("missing message accepted")
	}
}
