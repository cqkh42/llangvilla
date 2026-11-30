# Settings every user gets; each concern lives in its own module under modules/.
{ username, ... }:
{
  imports = [
    ./modules/plasma.nix
    ./modules/gtk.nix
    ./modules/firefox.nix
    ./modules/apps.nix
    ./modules/git.nix
    ./modules/gh.nix
    ./modules/shell.nix
    ./modules/terminal.nix
    ./modules/notices.nix
  ];

  home.username = username;
  home.homeDirectory = "/home/${username}";

  # The home-manager release this config was first written against. Leave it
  # unchanged on upgrades: it guards against changed defaults, not a version pin.
  home.stateVersion = "26.05";

  # Arch, not NixOS: session variables and XDG_DATA_DIRS for Nix-installed things.
  targets.genericLinux.enable = true;

  # GUI apps, themes and anything that plugs into Plasma come from pacman
  # (Ansible); Nix supplies dotfiles, settings and command-line tools.
  programs.home-manager.enable = true;

  # Applied by Ansible, not read interactively: keep the run's output short.
  news.display = "silent";

  # Weekly (a user timer, caught up at the next login if missed): delete generations
  # older than 30 days, so the user layer can be rolled back that far, then collect
  # whatever in the Nix store nothing uses any more.
  services.home-manager.autoExpire = {
    enable = true;
    frequency = "weekly";
    store.cleanup = true;
  };
}
