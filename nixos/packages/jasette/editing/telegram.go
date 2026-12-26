package main

import (
	"context"
	"errors"
	"time"

	"github.com/gotd/td/tg"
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
	conv, id, ok := parseMsgKey(cmd.ID)
	if !ok || conv != cmd.Conv {
		editError(cmd, errors.New("Invalid Telegram message"))
		return
	}
	api := p.tgAPI()
	if api == nil {
		editError(cmd, errors.New("Telegram is not connected"))
		return
	}
	peer, err := p.inputPeer(cmd.Conv)
	if err != nil {
		editError(cmd, err)
		return
	}
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	req := &tg.MessagesEditMessageRequest{Peer: peer, ID: id}
	req.SetMessage(text)
	if _, err = api.MessagesEditMessage(ctx, req); err != nil {
		editError(cmd, explainSend(err))
		return
	}
	if r = p.getMsg(cmd.ID); r != nil {
		r.Body, r.Text, r.Edited = text, text, true
		if r.ReplyText != "" {
			r.Text = quoteLine(r.ReplyText) + text
		}
		p.putMsg(r)
		p.noteLastIfLatest(r.Conv, r)
		p.emitNow(r)
	}
}
