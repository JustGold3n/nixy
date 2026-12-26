package main

import (
	"context"
	"time"

	"go.mau.fi/whatsmeow/types"
)

func (p *Pont) edit(cmd Cmd) {
	r := p.getMsg(cmd.ID)
	var m *Message
	if r != nil {
		m = &r.Message
	}
	text, err := validateEdit(cmd, m)
	if err != nil {
		editError(cmd, err)
		return
	}
	cli, err := p.readyClient()
	if err != nil {
		editError(cmd, err)
		return
	}
	jid, err := types.ParseJID(cmd.Conv)
	if err != nil {
		editError(cmd, err)
		return
	}
	p.activity()
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	var reply *msgRow
	if r.ReplyTo != "" {
		reply = p.getMsg(r.ReplyTo)
	}
	_, err = cli.SendMessage(ctx, jid, cli.BuildEdit(jid, cmd.ID, textMessage(cli, text, reply)))
	if err != nil {
		editError(cmd, err)
		return
	}
	// Re-read so receipts and reactions received during the request survive.
	if r = p.getMsg(cmd.ID); r != nil {
		r.Body, r.Text, r.Edited = text, text, true
		if r.ReplyText != "" {
			r.Text = quoteLine(r.ReplyText) + text
		}
		p.putMsg(r)
		p.noteLastIfLatest(r.Conv, r)
		p.emitMsg(r, false)
	}
}
