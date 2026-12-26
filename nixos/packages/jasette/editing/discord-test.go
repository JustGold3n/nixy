package main

import (
	"encoding/json"
	"io"
	"net/http"
	"strings"
	"testing"

	"github.com/bwmarrin/discordgo"
)

type editTransport func(*http.Request) (*http.Response, error)

func (f editTransport) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

func TestEditUsesNativePatchAndKeepsOriginalOnRejection(t *testing.T) {
	for _, status := range []int{200, 403} {
		t.Run(http.StatusText(status), func(t *testing.T) {
			_, events := capture(t)
			session, err := discordgo.New("synthetic-token")
			if err != nil {
				t.Fatal(err)
			}
			session.MaxRestRetries = 0
			requests := 0
			session.Client = &http.Client{Transport: editTransport(func(r *http.Request) (*http.Response, error) {
				requests++
				if r.Method != "PATCH" || !strings.HasSuffix(r.URL.Path, "/channels/50/messages/100") {
					t.Fatalf("expected edit of the existing message, got %s %s", r.Method, r.URL)
				}
				var body map[string]any
				if err := json.NewDecoder(r.Body).Decode(&body); err != nil || body["content"] != "after" {
					t.Fatalf("edit body: %v, %v", body, err)
				}
				response := `{"id":"100","channel_id":"50","content":"after","author":{"id":"1"}}`
				if status != 200 {
					response = `{"code":50013,"message":"Missing Permissions"}`
				}
				return &http.Response{StatusCode: status, Header: make(http.Header), Body: io.NopCloser(strings.NewReader(response)), Request: r}, nil
			})}
			original := Message{ID: "100", Conv: "50", Text: "before", FromMe: true, Kind: "discord", TmpID: "local-draft",
				Reactions: []Reaction{{Emoji: "❤️", FromMe: true}}}
			p := &Pont{ctx: t.Context(), sess: session, me: &discordgo.User{ID: "1"},
				msgs: map[string][]Message{"50": {original}}}
			p.edit(Cmd{ID: "100", Conv: "50", Text: "after"})
			if requests != 1 || len(p.msgs["50"]) != 1 {
				t.Fatalf("requests=%d, messages=%d", requests, len(p.msgs["50"]))
			}
			got := p.msgs["50"][0]
			if got.TmpID != original.TmpID || len(got.Reactions) != 1 {
				t.Fatalf("edit lost existing message metadata: %+v", got)
			}
			if status == 200 {
				if got.Text != "after" || !got.Edited || got.ID != original.ID || !got.FromMe {
					t.Fatalf("edited message: %+v", got)
				}
				if find(events(), "message") == nil {
					t.Fatal("missing confirmed edit event")
				}
			} else {
				if got.Text != original.Text || got.Edited {
					t.Fatalf("rejected edit changed the original: %+v", got)
				}
				event := find(events(), "error")
				if event == nil || event["where"] != "edit" || event["id"] != "100" || event["conv"] != "50" {
					t.Fatalf("edit error: %v", event)
				}
			}
		})
	}
}
