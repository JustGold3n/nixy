# Jasette updates on nixtop

The Glass theme uses Suzuha's wallpaper palette and stays dark, including when
the desktop switches to light mode. Open windows pick up palette changes within
a second. The sandbox reads only the custom-theme directory at
`~/.config/strata/themes/`; Jasette cannot change those files. Menus stay opaque
for legibility, while the main panels are translucent. Missing or incomplete
palettes preserve the last usable colors, with a dark fallback at startup.

Image attachments open in Jasette's viewer from both the conversation and the
media gallery, including after downloading an original. Click the close button
or press Escape to return. Videos and image formats the native viewer cannot
decode open in a floating player inside the same Flatpak sandbox. The window
keeps the media's aspect ratio and fits the screen. Space pauses playback, the
arrow keys seek, and Q closes the player. Playback accepts local files only.
Instagram reel web links continue to use Little Zen.

Images and videos have a download button in the conversation and media gallery.
The image viewer also has a download button beside Close. Choose a destination
in the Save dialog; Jasette fetches the original when only a preview is cached
and saves it in the background. The button shows a checkmark after saving.
Canceling the dialog leaves the attachment alone, and failed saves can be retried.

The message box wraps long drafts visually and grows up to six rows before
scrolling. Wrapping adds no newline characters to a sent message. Enter sends;
Shift+Enter inserts an intentional line break.

Message date labels and conversation-list dates follow the interface language,
including weekday and month names. The English interface shows English dates.

Press **Up Arrow** in an empty composer to edit your most recent editable message
in the conversation. To edit another sent text message, right-click it or open
its three-dot menu and choose **Edit**. WhatsApp, Signal, Telegram, Messenger,
Instagram, and Discord use their platform's edit operation, alongside Slack, Matrix,
Mastodon, XMPP, and Zulip support. The new bridge support covers your own confirmed
text messages without attachments. Enter submits the change; **Cancel** or
Escape restores the draft you had before editing. The original message stays
visible until the platform confirms the change. Rejected edits keep your text
available to retry. The English interface shows errors in English and logs
untranslated service details. Platform time limits and permissions still apply.

The local server sends desktop notifications when Jasette's window is closed.
It uses the desktop app's notification and preview preferences, and respects
private conversations, mutes, spam, trash, and channels. Cached messages and
edits do not notify again. While the desktop is connected, it handles its own
notifications so the server does not duplicate them. Clicking a background
notification opens Jasette through its desktop entry.
While Jasette is focused, desktop alerts stay silent even for other chats.
Launching Jasette again focuses the existing window. The visible conversation
refreshes each minute while Jasette is focused, so messages missed by the live
connection can catch up without generating new alerts.
Both notification paths use the existing desktop D-Bus permission directly, so
each new alert gets a fresh ID and appears as a banner instead of replacing an
old history entry through the Flatpak portal.

`jasette-update.timer` checks Jasette's signed Flatpak repository hourly, with up
to ten minutes of random delay. Missed checks run after the computer wakes or
the user logs in. Checks and builds run as the user, without switching NixOS.

New releases are downloaded first. The updater reads the source revision from
the signed release manifest, rebuilds the desktop, local server, and editing
bridges with the local patches, and checks for newly requested sandbox
permissions. Build failures and new permissions stop the update and produce a
desktop notification. A failed release is retried only with `--retry` or when
a newer release appears.

Installation waits until Jasette is closed. It stops background sync, backs up
the local Jasette data, installs matching components, and restarts sync on
`127.0.0.1:47800`. If server startup fails, it restores the previous components
and data. The next launch uses the new desktop version; an open window is never
closed by the updater.

State, build logs, and the previous data backup are kept privately under
`~/.local/state/jasette-updates/`. Account data remains under
`~/.var/app/net.jasette.Jasette/data/jasette/`. No credentials are needed in this
repository. The original source pins are the fallback when no update has been
installed yet.

```sh
systemctl --user list-timers jasette-update.timer
jasette-update --check
jasette-update --retry
journalctl --user -u jasette-update.service
```
