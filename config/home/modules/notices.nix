# The config's notices on the desktop. At each desktop login, an autostart entry
# shows each one as a notification that stays until dismissed, and logs it
# (journalctl -t llangvilla-notices; the VM test reads that). Two kinds:
# - System notices: the checks (firmware updates, disk health, an overdue apply;
#   the installer's first-boot failure) write them to the login message,
#   /etc/motd.d/llangvilla-*, which only SSH and the text console show.
# - Setup reminders: one-time steps only the user can do (signing in), checked
#   here because only the user's session sees their keyring and home. Each check
#   is offline and quick, so a machine without network shows no false alarm.
# A plain file, so the switch needs no desktop session (first boot).
{ config, pkgs, ... }:
let
  gh = config.programs.gh.package;
  show = pkgs.writeShellScript "llangvilla-notices" ''
    log() { ${pkgs.util-linux}/bin/logger -t llangvilla-notices "$*"; }

    # notify NAME ICON TEXT
    notify() {
      # Plasma's notification service may still be starting: try for up to 30 s.
      for _ in $(seq 1 15); do
        if ${pkgs.libnotify}/bin/notify-send --app-name=llangvilla --urgency=critical \
          --icon="$2" "llangvilla" "$3"; then
          log "shown $1"
          return
        fi
        sleep 2
      done
      log "could not show $1"
    }

    for f in /etc/motd.d/llangvilla-*; do
      [ -s "$f" ] || continue
      notify "''${f##*/}" dialog-warning "$(cat "$f")"
    done

    # gh auth token reads the stored login only; gh auth status would ask GitHub.
    if ! ${gh}/bin/gh auth token --hostname github.com >/dev/null 2>&1; then
      notify setup-gh dialog-information \
        "Not signed in to GitHub, so git can't push. Run: gh auth login"
    fi
  '';
in
{
  xdg.configFile."autostart/llangvilla-notices.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=llangvilla notices
    Comment=Show the config's notices (firmware, disks, upgrades) and setup reminders after login
    Exec=${show}
    NoDisplay=true
    X-KDE-autostart-phase=2
  '';
}
