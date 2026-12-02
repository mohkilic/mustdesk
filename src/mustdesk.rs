use base::config::keys;
use hbb_common::config;

const APP_NAME: &str = "MustDesk";

/// Brands the build and pins the company server. The server values come from the build
/// environment (`MUSTDESK_SERVER`, `MUSTDESK_KEY`, `MUSTDESK_API`), so the same source builds
/// for another server without edits; an unset value leaves that option user-configurable.
/// `custom.txt` cannot carry this: it must be signed with RustDesk's own key.
pub fn apply_branding() {
    *config::APP_NAME.write().unwrap() = APP_NAME.to_owned();
    let pinned = [
        (keys::OPTION_CUSTOM_RENDEZVOUS_SERVER, option_env!("MUSTDESK_SERVER")),
        (keys::OPTION_RELAY_SERVER, option_env!("MUSTDESK_SERVER")),
        (keys::OPTION_KEY, option_env!("MUSTDESK_KEY")),
        (keys::OPTION_API_SERVER, option_env!("MUSTDESK_API")),
    ];
    let mut overwrite = config::OVERWRITE_SETTINGS.write().unwrap();
    for (key, value) in pinned {
        if let Some(value) = value.filter(|v| !v.is_empty()) {
            overwrite.insert(key.to_owned(), value.to_owned());
        }
    }
    drop(overwrite);
    config::DEFAULT_LOCAL_SETTINGS
        .write()
        .unwrap()
        .insert(keys::OPTION_LANGUAGE.to_owned(), "tr".to_owned());
    config::BUILTIN_SETTINGS
        .write()
        .unwrap()
        .insert(keys::OPTION_HIDE_POWERED_BY_ME.to_owned(), "Y".to_owned());
    apply_role(option_env!("MUSTDESK_ROLE").unwrap_or_default());
}

/// `teknik`: technicians only connect out, so no one (another technician included) can
/// connect to them. `musteri`: customers can only be connected to, and report the shared
/// address book their device belongs to, so it shows up in the technicians' list.
fn apply_role(role: &str) {
    let conn_type = match role {
        "teknik" => "outgoing",
        "musteri" => "incoming",
        _ => return,
    };
    config::HARD_SETTINGS
        .write()
        .unwrap()
        .insert("conn-type".to_owned(), conn_type.to_owned());
    if role == "musteri" {
        let book = option_env!("MUSTDESK_AB")
            .filter(|v| !v.is_empty())
            .unwrap_or("Musteriler");
        config::DEFAULT_SETTINGS.write().unwrap().insert(
            keys::OPTION_PRESET_ADDRESS_BOOK_NAME.to_owned(),
            book.to_owned(),
        );
    }
}

/// MustDesk runs against the open-source hbbs, which never sends the rendezvous `KeyExchange`.
/// With an access token set (logged in to the API server), the client waits for that exchange
/// before punching and fails with "Failed to secure tcp: deadline has elapsed". That server does
/// not read the token either, so it is withheld instead of being sent over the plain socket.
pub fn rendezvous_token(_access_token: String) -> String {
    String::new()
}

#[cfg(test)]
mod tests {
    use hbb_common::config;

    #[test]
    fn access_token_is_not_sent_to_rendezvous_server() {
        assert!(super::rendezvous_token("secret".to_owned()).is_empty());
    }

    #[test]
    fn technician_build_cannot_be_connected_to() {
        super::apply_role("teknik");
        assert!(config::is_outgoing_only());
        assert!(!config::is_incoming_only());
        super::apply_role("musteri");
        assert!(config::is_incoming_only());
        assert!(!config::is_outgoing_only());
        config::HARD_SETTINGS.write().unwrap().remove("conn-type");
    }
}
