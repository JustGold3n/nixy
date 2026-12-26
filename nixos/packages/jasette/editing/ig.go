package main

import (
	"context"
	"errors"
	"strconv"
	"strings"
	"time"

	"go.mau.fi/mautrix-meta/pkg/instameow/slidetypes"
	"go.mau.fi/mautrix-meta/pkg/messagix/methods"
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
	cli, c := p.client(), p.conv(cmd.Conv)
	if cli == nil || c == nil {
		editError(cmd, errors.New("Instagram is not connected to this conversation"))
		return
	}
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	igid, _, err := p.ensureIGID(ctx, cli, cmd.Conv, c)
	if err != nil {
		editError(cmd, explain(err))
		return
	}
	if igid == "" {
		editError(cmd, errors.New("Instagram could not identify this conversation"))
		return
	}
	response, err := cli.EditMessage(ctx, &slidetypes.EditMessageRequest{
		ThreadID: igid, TargetMessageID: cmd.ID,
		Body:               slidetypes.SensitiveString{Value: text},
		OfflineThreadingID: strconv.FormatInt(methods.GenerateEpochID(), 10),
	})
	if err != nil {
		editError(cmd, explain(err))
		return
	}
	r = p.getMsg(cmd.ID)
	if r == nil || r.Conv != cmd.Conv || r.System != "" {
		editError(cmd, errors.New("Message not found in this conversation"))
		return
	}
	if r.Edited && strings.TrimPrefix(r.Text, quotePart(r.Text)) == text {
		// A live update can arrive before the GraphQL response.
		p.emitNow(r)
		return
	}
	if !confirmsInstagramEdit(response, cmd.ID) {
		editError(cmd, errors.New("Instagram did not confirm the edit"))
		return
	}
	r.Text, r.Edited = quotePart(r.Text)+text, true
	p.putMsg(r)
	p.noteLastIfLatest(cmd.Conv, r)
	p.emitNow(r)
}

func confirmsInstagramEdit(response *slidetypes.EditMessageResponse, id string) bool {
	return response != nil && id != "" && (response.Message.ID == id || response.Message.MessageID == id)
}

// Some history responses omit edit metadata. Keep a confirmed text edit when
// such a snapshot also lacks an edit marker.
func mergeInstagramEdit(current, previous *msgRow) {
	if current.Text == "" || current.System != "" || current.Kind == "admin" || len(current.Attachments) != 0 {
		return
	}
	if previous.Edited && !current.Edited {
		current.Text, current.Edited = previous.Text, true
	} else if current.Edited && quotePart(current.Text) == "" {
		current.Text = quotePart(previous.Text) + current.Text
	}
}
