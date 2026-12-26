package main

import (
	"testing"
	"time"

	"go.mau.fi/mautrix-meta/pkg/instameow"
	"go.mau.fi/mautrix-meta/pkg/instameow/slidetypes"
)

func TestInstagramRecentFetchAfterPreload(t *testing.T) {
	const conv = "test-conversation"
	c := &convState{}
	p := &Pont{loaded: map[string]int64{}}
	now := time.Now()
	if p.beginLatestFetch(Cmd{Conv: conv}, c, now) {
		t.Fatal("an offline request must not claim a refresh")
	}
	p.cli = &instameow.Client{}
	if !p.beginLatestFetch(Cmd{Conv: conv, Auto: true}, c, now) {
		t.Fatal("the first preload must fetch recent messages")
	}
	p.loaded[conv] = 100
	if p.beginLatestFetch(Cmd{Conv: conv}, c, now.Add(time.Second)) {
		t.Fatal("recent requests must share a cooldown")
	}
	later := now.Add(time.Minute)
	if p.beginLatestFetch(Cmd{Conv: conv, Auto: true}, c, later) ||
		p.beginLatestFetch(Cmd{Conv: conv, Before: "old"}, c, later) {
		t.Fatal("preload and older history must keep their existing behavior")
	}
	if !p.beginLatestFetch(Cmd{Conv: conv}, c, later) {
		t.Fatal("desktop history must fetch recent messages after a preload")
	}
}

func TestInstagramEditConfirmation(t *testing.T) {
	for _, test := range []struct {
		name     string
		response *slidetypes.EditMessageResponse
		want     bool
	}{
		{"missing", nil, false},
		{"empty", &slidetypes.EditMessageResponse{}, false},
		{"different message", &slidetypes.EditMessageResponse{Message: slidetypes.SentMessage{ID: "other"}}, false},
		{"message ID", &slidetypes.EditMessageResponse{Message: slidetypes.SentMessage{MessageID: "target"}}, true},
		{"node ID", &slidetypes.EditMessageResponse{Message: slidetypes.SentMessage{ID: "target"}}, true},
	} {
		t.Run(test.name, func(t *testing.T) {
			if got := confirmsInstagramEdit(test.response, "target"); got != test.want {
				t.Fatalf("confirmation = %v, want %v", got, test.want)
			}
		})
	}
}

func TestInstagramHistoryPreservesConfirmedEdits(t *testing.T) {
	previous := &msgRow{Message: Message{Text: "↪ Alice : Hello\nEdited", Edited: true}}
	stale := &msgRow{Message: Message{Text: "Original"}}
	mergeInstagramEdit(stale, previous)
	if stale.Text != previous.Text || !stale.Edited {
		t.Fatalf("stale snapshot discarded the confirmed edit: %+v", stale.Message)
	}
	newer := &msgRow{Message: Message{Text: "New edit", Edited: true}}
	mergeInstagramEdit(newer, previous)
	if newer.Text != "↪ Alice : Hello\nNew edit" {
		t.Fatalf("updated snapshot lost the edit or reply: %q", newer.Text)
	}
	removed := &msgRow{Message: Message{Text: "Message removed", System: "deleted"}}
	mergeInstagramEdit(removed, previous)
	if removed.Text != "Message removed" || removed.Edited {
		t.Fatalf("deletion was replaced by the old message: %+v", removed.Message)
	}
}
