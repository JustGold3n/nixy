//! Localize bridge failures before showing them in the desktop UI.

pub(crate) fn message<'a>(
    operation: &str,
    raw: &'a str,
    english_text: Option<&'a str>,
    english: bool,
) -> &'a str {
    if !english {
        return raw;
    }
    if let Some(text) = english_text.filter(|text| !text.is_empty()) {
        return text;
    }
    match raw {
        "Instagram a fermé la session : reconnecte-toi" => {
            "Your Instagram session ended. Sign in again."
        }
        "Instagram demande une vérification du compte : ouvre instagram.com dans un navigateur, puis reconnecte-toi"
        | "Instagram demande de confirmer que c'est bien toi : ouvre instagram.com, puis reconnecte-toi" => {
            "Instagram requires an account check. Open instagram.com, then sign in again."
        }
        "Instagram demande d'accepter ses conditions : ouvre instagram.com, puis reconnecte-toi" => {
            "Accept Instagram's terms on instagram.com, then sign in again."
        }
        "compte Instagram suspendu" => "Instagram suspended this account.",
        "Instagram limite le compte : ouvre l'application ou instagram.com" => {
            "Instagram restricted this account. Check the Instagram app or instagram.com."
        }
        "Instagram limite les connexions : réessaie dans quelques minutes" => {
            "Instagram is rate-limiting requests. Try again in a few minutes."
        }
        "conversation introuvable sur Instagram" => "Conversation not found on Instagram.",
        "Instagram ne répond pas (délai dépassé)" => "Instagram did not respond in time.",
        "Instagram n'est pas connecté" => "Instagram is not connected.",
        "Instagram n'a pas confirmé l'envoi" => "Instagram did not confirm the send.",
        // These are already localized by the packaged edit bridges.
        "The edited message cannot be empty"
        | "Message not found in this conversation"
        | "Only your own sent messages can be edited"
        | "Only text messages can be edited here"
        | "Instagram is not connected to this conversation"
        | "Instagram could not identify this conversation"
        | "Instagram did not confirm the edit"
        | "Messenger is not connected"
        | "Messenger did not confirm the edit; the message may be too old to edit"
        | "Unknown Messenger conversation"
        | "Invalid Telegram message"
        | "Telegram is not connected"
        | "Invalid Signal message"
        | "Signal is not connected"
        | "Discord limits messages to 2000 characters" => raw,
        _ => match operation {
            "edit" => "Could not edit the message. See the Jasette logs for details.",
            "send" | "send_media" => {
                "Could not send the message. See the Jasette logs for details."
            }
            "delete" | "retirer" => "Could not delete the item. See the Jasette logs for details.",
            "react" => "Could not update the reaction. See the Jasette logs for details.",
            "messages" => "Could not load messages. See the Jasette logs for details.",
            "conversations" => "Could not load conversations. See the Jasette logs for details.",
            "search" | "search_messages" => "Search failed. See the Jasette logs for details.",
            "download" | "download_original" => {
                "Download failed. See the Jasette logs for details."
            }
            "login" | "login_code" | "pair" => {
                "Could not connect the account. See the Jasette logs for details."
            }
            "chercher_salons" | "serveurs_salons" => {
                "Could not list channels. See the Jasette logs for details."
            }
            "rejoindre_salon" => "Could not join the channel. See the Jasette logs for details.",
            "quitter_salon" => "Could not leave the channel. See the Jasette logs for details.",
            "cle_recuperation" => {
                "Could not use the recovery key. See the Jasette logs for details."
            }
            _ => "The service returned an error. See the Jasette logs for details.",
        },
    }
}

#[cfg(test)]
mod tests {
    use super::message;

    #[test]
    fn english_replaces_french_and_untranslated_service_details() {
        let timeout = "Instagram ne répond pas (délai dépassé)";
        assert_eq!(
            message("edit", timeout, None, true),
            "Instagram did not respond in time."
        );
        assert_eq!(message("edit", timeout, None, false), timeout);
        assert_eq!(
            message("edit", timeout, Some("Try again"), true),
            "Try again"
        );
        assert_eq!(
            message("edit", "Modification refusée", Some(""), true),
            "Could not edit the message. See the Jasette logs for details."
        );
        let validation = "Only your own sent messages can be edited";
        assert_eq!(message("edit", validation, None, true), validation);
    }
}
