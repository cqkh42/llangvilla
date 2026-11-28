# Firefox in Colloid dark (docs/decisions.md, 30). Firefox itself is pacman's; this
# declares its profile so the theme is in place before Firefox first runs. The
# profile's chrome/ links to Colloid's Firefox theme, which Ansible installs at
# theme.json's firefoxChrome (the theme role), so the CSS follows the pinned commit.
# The profile is named after the login user (host.json).
{ config, username, ... }:
let
  theme = builtins.fromJSON (builtins.readFile ../theme.json);
  ff = config.programs.firefox;
in
{
  programs.firefox = {
    enable = true;
    package = null; # installed by Ansible (packages role)
    profiles.${username} = {
      id = 0;
      settings = {
        # Colloid's user.js: load userChrome.css, let its symbolic icons take colours.
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        "svg.context-properties.content.enabled" = true;
        "browser.uidensity" = 0;
        # The theme draws a GTK-style header bar: tabs in it, no second title bar.
        "browser.tabs.inTitlebar" = 1;
        # Dark whatever Firefox guesses from the desktop: there is one theme, dark.
        "ui.systemUsesDarkTheme" = 1;
        # KDE's file dialogs (xdg-desktop-portal-kde) instead of GTK's.
        "widget.use-xdg-desktop-portal.file-picker" = 1;
      };
    };
  };

  home.file."${ff.profilesPath}/${ff.profiles.${username}.path}/chrome".source =
    config.lib.file.mkOutOfStoreSymlink theme.firefoxChrome;
}
