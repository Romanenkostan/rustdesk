use base::config::keys;
use hbb_common::{anyhow::ensure, config, ResultType};

const HOST: &str = "remote.intruvis.com";
const PUBLIC_KEY: &str = "1Kxyt9klNYCvSkwKcJNOFq5xzxW5q15i5cZTn+CL2fI=";

pub fn initialize() -> ResultType<()> {
    ensure!(
        !HOST.is_empty() && crate::common::get_rs_pk(PUBLIC_KEY).is_some(),
        "Invalid Intruvis Remote server configuration"
    );
    *config::APP_NAME.write().unwrap() = "Intruvis Remote".into();
    // Overrides keep stored preferences from selecting public servers or password-only access.
    for (map, pairs) in [
        (
            &*config::OVERWRITE_SETTINGS,
            &[
                (keys::OPTION_CUSTOM_RENDEZVOUS_SERVER, HOST),
                (keys::OPTION_RELAY_SERVER, HOST),
                (keys::OPTION_KEY, PUBLIC_KEY),
                (keys::OPTION_APPROVE_MODE, "click"),
                (keys::OPTION_VERIFICATION_METHOD, "use-temporary-password"),
                (keys::OPTION_ENABLE_TRUSTED_DEVICES, "N"),
                (keys::OPTION_ALLOW_AUTO_UPDATE, "N"),
            ][..],
        ),
        (
            &*config::OVERWRITE_LOCAL_SETTINGS,
            &[(keys::OPTION_ENABLE_CHECK_UPDATE, "N")],
        ),
        (
            &*config::BUILTIN_SETTINGS,
            &[
                (keys::OPTION_DISABLE_CHANGE_PERMANENT_PASSWORD, "Y"),
                (keys::OPTION_REGISTER_DEVICE, "N"),
            ],
        ),
        (
            &*config::HARD_SETTINGS,
            &[
                ("disable-installation", "Y"),
                ("disable-account", "Y"),
                ("disable-ab", "Y"),
            ],
        ),
    ] {
        map.write()
            .unwrap()
            .extend(pairs.iter().map(|&(k, v)| (k.to_owned(), v.to_owned())));
    }
    Ok(())
}

pub fn blocked_command(arg: &str) -> bool {
    matches!(
        arg,
        "--install"
            | "--silent-install"
            | "--after-install"
            | "--before-uninstall"
            | "--uninstall"
            | "--update"
            | "--install-service"
            | "--uninstall-service"
            | "--service"
            | "--server"
            | "--tray"
            | "--import-config"
            | "--config"
            | "--password"
    )
}

#[cfg(test)]
mod tests {
    #[test]
    fn portable_commands() {
        for arg in ["--elevate", "--run-as-system", "--portable-service"] {
            assert!(!super::blocked_command(arg));
        }
        for arg in [
            "--silent-install",
            "--install-service",
            "--service",
            "--server",
            "--update",
            "--import-config",
        ] {
            assert!(super::blocked_command(arg));
        }
    }
}
