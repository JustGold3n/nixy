package main

import (
	"context"
	"errors"
	"time"

	"github.com/bwmarrin/discordgo"
)

func (p *Pont) edit(cmd Cmd) {
	p.mu.Lock()
	var m *Message
	if cached := p.recalled(cmd.Conv, cmd.ID); cached != nil {
		copy := *cached
		m = &copy
	}
	p.mu.Unlock()
	text, err := validateEdit(cmd, m)
	if err != nil {
		editError(cmd, err)
		return
	}
	if len([]rune(text)) > 2000 {
		editError(cmd, errors.New("Discord limits messages to 2000 characters"))
		return
	}
	sess, err := p.api()
	if err != nil {
		editError(cmd, err)
		return
	}
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	if err = p.rest.wait(ctx); err != nil {
		editError(cmd, err)
		return
	}
	dm, err := sess.ChannelMessageEditComplex(&discordgo.MessageEdit{ID: cmd.ID, Channel: rawChannel(cmd.Conv), Content: &text}, referer(cmd.Conv), discordgo.WithContext(ctx))
	if err != nil {
		editError(cmd, explainSend(err))
		return
	}
	p.mu.Lock()
	updated := *m
	if cached := p.recalled(cmd.Conv, cmd.ID); cached != nil {
		updated = *cached
	}
	updated.Text, updated.Edited = renderContent(dm.Content, p), true
	if updated.ReplyText != "" {
		updated.Text = quoteLine(updated.ReplyText) + updated.Text
	}
	updated.LinkPreview = linkPreviewOf(dm)
	p.remember(updated)
	changed := false
	if c := p.chans[cmd.Conv]; c != nil && c.lastID == cmd.ID {
		changed = p.noteLast(c, updated)
	}
	p.mu.Unlock()
	emit("message", map[string]any{"item": updated})
	if changed {
		p.emitConv(cmd.Conv, false)
	}
}
