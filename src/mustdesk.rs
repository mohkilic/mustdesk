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
    let book = option_env!("MUSTDESK_AB")
        .filter(|v| !v.is_empty())
        .unwrap_or("Musteriler");
    if role == "teknik" {
        // Support sessions use text chat only, and are not recorded.
        config::BUILTIN_SETTINGS
            .write()
            .unwrap()
            .insert(keys::OPTION_HIDE_TOOLBAR_VOICE_CALL.to_owned(), "Y".to_owned());
        let mut local = config::OVERWRITE_LOCAL_SETTINGS.write().unwrap();
        local.insert(keys::OPTION_HIDE_RECORDING_BUTTON.to_owned(), "Y".to_owned());
        local.insert(keys::OPTION_ALLOW_AUTO_RECORD_OUTGOING.to_owned(), "N".to_owned());
        drop(local);
        // Start on the shared customer list, before the recent and favourite tabs. The tabs for
        // LAN discovery and accessible devices start hidden; a right-click on the row shows them.
        let mut defaults = config::DEFAULT_LOCAL_SETTINGS.write().unwrap();
        for (key, value) in [
            (keys::OPTION_FLUTTER_PEER_TAB_INDEX, "3"),
            (keys::OPTION_FLUTTER_PEER_TAB_ORDER, "[3,0,1,2,4]"),
            (keys::OPTION_FLUTTER_PEER_TAB_VISIBLE, "[true,true,false,true,false]"),
            (keys::OPTION_FLUTTER_CURRENT_AB_NAME, book),
        ] {
            defaults.insert(key.to_owned(), value.to_owned());
        }
    }
    if role == "musteri" {
        config::DEFAULT_SETTINGS.write().unwrap().insert(
            keys::OPTION_PRESET_ADDRESS_BOOK_NAME.to_owned(),
            book.to_owned(),
        );
        // The customer only shows its ID; the install script still configures it from the CLI.
        let mut hard = config::HARD_SETTINGS.write().unwrap();
        hard.insert("disable-settings".to_owned(), "Y".to_owned());
        hard.insert("disable-account".to_owned(), "Y".to_owned());
        drop(hard);
        config::BUILTIN_SETTINGS.write().unwrap().insert(
            keys::OPTION_ALLOW_COMMAND_LINE_SETTINGS_WHEN_SETTINGS_DISABLED.to_owned(),
            "Y".to_owned(),
        );
    }
}

/// Customers report their access password with the shared address book entry, so technicians
/// connect without typing it. It is only sent to an HTTPS API server, never in plain text.
pub fn add_preset_password(sysinfo: &mut serde_json::Value, url: &str) {
    if !url.starts_with("https://") {
        return;
    }
    let password = config::Config::get_option(keys::OPTION_PRESET_ADDRESS_BOOK_PASSWORD);
    if !password.is_empty() {
        sysinfo[keys::OPTION_PRESET_ADDRESS_BOOK_PASSWORD] = serde_json::json!(password);
    }
}

/// MustDesk runs against the open-source hbbs, which never sends the rendezvous `KeyExchange`.
/// With an access token set (logged in to the API server), the client waits for that exchange
/// before punching and fails with "Failed to secure tcp: deadline has elapsed". That server does
/// not read the token either, so it is withheld instead of being sent over the plain socket.
pub fn rendezvous_token(_access_token: String) -> String {
    String::new()
}

/// The open-source hbbs answers an explicit ID change with NOT_SUPPORT, yet registers any free ID
/// a client announces. So the ID is written locally and the service registers it; if another
/// machine owns it, the service gets UUID_MISMATCH and falls back to a generated ID.
#[cfg(not(any(target_os = "android", target_os = "ios")))]
pub fn set_id_locally(res: String, id: &str) -> String {
    if res != "server_not_support" {
        return res;
    }
    match crate::ipc::set_config("id", id.to_owned()) {
        Ok(()) => String::new(),
        Err(err) => err.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use hbb_common::config;

    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    #[test]
    fn id_taken_on_the_server_is_still_reported() {
        assert_eq!(
            super::set_id_locally("Not available".to_owned(), "MUSTDESK_TEST"),
            "Not available"
        );
    }

    #[test]
    fn access_token_is_not_sent_to_rendezvous_server() {
        assert!(super::rendezvous_token("secret".to_owned()).is_empty());
    }

    #[test]
    fn technician_build_cannot_be_connected_to() {
        super::apply_role("teknik");
        assert!(config::is_outgoing_only());
        assert!(!config::is_incoming_only());
        assert_eq!(config::LocalConfig::get_option("hide-recording-button"), "Y");
        assert_eq!(config::LocalConfig::get_flutter_option("peer-tab-index"), "3");
        assert_eq!(
            config::LocalConfig::get_flutter_option("current-ab-name"),
            option_env!("MUSTDESK_AB")
                .filter(|v| !v.is_empty())
                .unwrap_or("Musteriler")
        );
        config::DEFAULT_LOCAL_SETTINGS.write().unwrap().clear();
        config::OVERWRITE_LOCAL_SETTINGS.write().unwrap().clear();
        config::BUILTIN_SETTINGS
            .write()
            .unwrap()
            .remove("hide-toolbar-voice-call");
        super::apply_role("musteri");
        assert!(config::is_incoming_only());
        assert!(!config::is_outgoing_only());
        let mut hard = config::HARD_SETTINGS.write().unwrap();
        for key in ["conn-type", "disable-settings", "disable-account"] {
            hard.remove(key);
        }
    }

    #[test]
    fn customer_password_is_only_reported_over_https() {
        config::Config::set_option(
            base::config::keys::OPTION_PRESET_ADDRESS_BOOK_PASSWORD.to_owned(),
            "pw".to_owned(),
        );
        let mut plain = serde_json::json!({});
        super::add_preset_password(&mut plain, "http://destek:21114/api/heartbeat");
        assert!(plain.get("preset-address-book-password").is_none());
        let mut secure = serde_json::json!({});
        super::add_preset_password(&mut secure, "https://destek/api/heartbeat");
        assert_eq!(secure["preset-address-book-password"], "pw");
    }
}
