# GitHub CLI, and git's credentials for github.com through it. Signing in stays a
# one-time step by hand (`gh auth login`, docs/maintenance.md): a token in the
# repo or on the stick would break decision 2. The token goes to the keyring
# (KWallet's Secret Service), else to ~/.config/gh/hosts.yml, which home-manager
# leaves writable; config.yml is managed and read-only.
{
  programs.gh = {
    enable = true;
    # The repo's remote is HTTPS and there's no SSH key for GitHub by default.
    settings.git_protocol = "https";
    # Sets credential.https://github.com.helper (and gist) to `gh auth git-credential`.
    gitCredentialHelper.enable = true;
  };
}
