package main

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"go.mau.fi/mautrix-meta/pkg/messagix/socket"
	"go.mau.fi/whatsmeow"
	"go.mau.fi/whatsmeow/proto/waCommon"
	"go.mau.fi/whatsmeow/proto/waConsumerApplication"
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
	quote := ""
	if strings.HasPrefix(r.Text, "↪ ") {
		if end := strings.IndexByte(r.Text, '\n'); end >= 0 {
			quote = r.Text[:end+1]
		}
	}
	c := p.conv(cmd.Conv)
	if c == nil {
		editError(cmd, errors.New("Unknown Messenger conversation"))
		return
	}
	ctx, cancel := context.WithTimeout(p.ctx, time.Minute)
	defer cancel()
	if c.Type.IsWhatsApp() {
		if err = p.waitE2EE(ctx, time.Minute); err != nil {
			editError(cmd, err)
			return
		}
		wa := p.waClient()
		if wa == nil {
			editError(cmd, errors.New("Messenger is not connected"))
			return
		}
		chat := p.chatJID(c)
		key := &waCommon.MessageKey{RemoteJID: proto.String(chat.String()), ID: proto.String(cmd.ID), FromMe: proto.Bool(true)}
		if chat.Server != "msgr" && chat.Server != "s.whatsapp.net" {
			key.Participant = proto.String(wa.Store.ID.ToNonAD().String())
		}
		message := &waConsumerApplication.ConsumerApplication{
			Payload: &waConsumerApplication.ConsumerApplication_Payload{
				Payload: &waConsumerApplication.ConsumerApplication_Payload_Content{
					Content: &waConsumerApplication.ConsumerApplication_Content{
						Content: &waConsumerApplication.ConsumerApplication_Content_EditMessage{
							EditMessage: &waConsumerApplication.ConsumerApplication_EditMessage{
								Key: key, TimestampMS: proto.Int64(time.Now().UnixMilli()),
								Message: &waCommon.MessageText{Text: proto.String(text)},
							},
						},
					},
				},
			},
		}
		_, err = wa.SendFBMessage(ctx, chat, message, nil, whatsmeow.SendRequestExtra{ID: wa.GenerateMessageID()})
	} else {
		cli := p.client()
		if cli == nil {
			editError(cmd, errors.New("Messenger is not connected"))
			return
		}
		if err = cli.WaitUntilCanSendMessages(ctx, 15*time.Second); err == nil {
			resp, requestErr := cli.ExecuteTasks(ctx, &socket.EditMessageTask{MessageID: cmd.ID, Text: text})
			err = requestErr
			confirmed := false
			if resp != nil {
				for _, failed := range resp.LSHandleFailedTask {
					err = fmt.Errorf("Messenger refused the edit: %s", failed.Message)
				}
				for _, edited := range resp.LSEditMessage {
					if edited.MessageID == cmd.ID && edited.Text == text {
						confirmed = true
					}
				}
				p.handleTable(resp, false)
			}
			if err == nil && !confirmed {
				err = errors.New("Messenger did not confirm the edit; the message may be too old to edit")
			}
		}
	}
	if err != nil {
		editError(cmd, err)
		return
	}
	if r = p.getMsg(cmd.ID); r != nil {
		r.Text, r.Edited = quote+text, true
		p.putMsg(r)
		p.noteLast(cmd.Conv, r)
		p.emitMsg(r, false)
	}
}
