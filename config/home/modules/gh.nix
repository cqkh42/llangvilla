# GitHub CLI, and git's credentials for github.com through it. Signing in stays a
# one-time step by hand (`gh auth login`): a token can't go in this public repo
# or on the stick. The token goes to the keyring
# (KWallet's Secret Service), else to ~/.config/gh/hosts.yml, which home-manager
# leaves writable; config.yml is managed and read-only.
{ config, pkgs, ... }:
let
  # At each login, a terminal on `gh auth login` until it's done. It reads gh's host
  # list rather than asking gh for the token: the token is in KWallet, which may not
  # be open yet, and asking would prompt for it or wrongly say signed out.
  loginPrompt = pkgs.writeShellScript "gh-login-prompt" ''
    set -euo pipefail
    grep -qs '^github.com:' "''${XDG_CONFIG_HOME:-$HOME/.config}/gh/hosts.yml" && exit 0
    exec konsole --hold -e ${config.programs.gh.package}/bin/gh auth login \
      --hostname github.com --git-protocol https --web
  '';
in
{
  programs.gh = {
    enable = true;
    # The repo's remote is HTTPS and there's no SSH key for GitHub by default.
    settings.git_protocol = "https";
    # Sets credential.https://github.com.helper (and gist) to `gh auth git-credential`.
    gitCredentialHelper.enable = true;
  };

  xdg.configFile."autostart/gh-login-prompt.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=GitHub sign-in
    Exec=${loginPrompt}
    NoDisplay=true
  '';
}
