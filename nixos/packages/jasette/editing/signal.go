package main

import (
	"context"
	"errors"
	"time"

	"go.mau.fi/mautrix-signal/pkg/signalmeow"
	"go.mau.fi/mautrix-signal/pkg/signalmeow/protobuf/signalpb"
	"google.golang.org/protobuf/proto"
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
	cli := p.client()
	if cli == nil {
		editError(cmd, errors.New("Signal is not connected"))
		return
	}
	author, ts, err := parseMsgID(cmd.ID)
	if err != nil || author != cli.Store.ACI {
		editError(cmd, errors.New("Invalid Signal message"))
		return
	}
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	dm := &signalpb.DataMessage{Body: proto.String(text), Timestamp: proto.Uint64(uint64(time.Now().UnixMilli()))}
	content := signalmeow.WrapEditMessage(&signalpb.EditMessage{TargetSentTimestamp: proto.Uint64(ts), DataMessage: dm})
	if err := p.sendContent(ctx, cli, cmd.Conv, content); err != nil {
		editError(cmd, explainSend(err))
		return
	}
	if r = p.getMsg(cmd.ID); r != nil {
		r.Text, r.Edited = text, true
		p.putMsg(r)
		p.noteLastIfLatest(cmd.Conv, r)
		p.emitNow(r)
	}
}
