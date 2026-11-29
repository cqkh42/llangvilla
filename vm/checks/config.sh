#!/usr/bin/env bash
# What the config produced (vm/test-vm.sh config), run ON THE VM as the test user:
# vm/test-vm.sh pipes this file to `bash -s` over SSH, with the expected values (from
# config/home/theme.json and host.json) as environment variables. Prints one line per
# check; exits 1 if any failed. No `set -e`: every check runs.
# The helper functions below are called through `check NAME FUNCTION`, which
# ShellCheck can't follow.
# shellcheck disable=SC2329
# No pipefail: checks like `cmd | grep -q` must not fail when grep exits early.
set -u
: "${PW:?}" "${KEYBOARD:?}" "${LNF:?}" "${SCHEME:?}" "${ICONS:?}" "${GTK:?}" "${PLASMA:?}" "${DECO:?}"
: "${CURSOR:?}" "${CURSOR_SIZE:?}" "${FONT:?}" "${FONT_SIZE:?}" "${WP_NAME:?}" "${WP_SIZE:?}" "${FIREFOX_CHROME:?}"
: "${MONO_FONT:?}" "${MONO_SIZE:?}"
USER=${USER:-$(id -un)}   # set by SSH logins, but not guaranteed
fails=0
pass() { printf '  \e[32m✔\e[0m %s\n' "$1"; }
fail() { printf '  \e[31m✖\e[0m %s: %s\n' "$1" "$2"; fails=1; }
check() { local name=$1; shift; if out=$("$@" 2>&1 </dev/null); then pass "$name"; else fail "$name" "${out:-not as expected}"; fi; }
s() { printf '%s\n' "$PW" | sudo -S -p '' "$@"; }
img="/usr/share/wallpapers/$WP_NAME/contents/images/$WP_SIZE.jpg"
greeter=$(getent passwd plasmalogin | cut -d: -f6)

# login_screen
check "login screen: wallpaper drop-in"  s grep -qx "Image=file://$img" /etc/plasmalogin.conf.d/10-llangvilla.conf
# Once the login screen has started, Plasma replaces ColorScheme with the SHA-1 of the
# scheme file it applied (login_screen role): either means the scheme is set.
greeter_scheme() {
  local h
  h=$(sha1sum "/usr/share/color-schemes/$SCHEME.colors" | cut -d' ' -f1)
  s grep -qx -e "ColorScheme=$SCHEME" -e "ColorSchemeHash=$h" "$greeter/.config/kdeglobals"
}
check "login screen: colour scheme"      greeter_scheme
check "login screen: icons"              s grep -qx "Theme=$ICONS" "$greeter/.config/kdeglobals"
check "login screen: font"               s grep -q "^font=$FONT,$FONT_SIZE," "$greeter/.config/kdeglobals"
check "login screen: cursor"             s grep -qx "cursorTheme=$CURSOR" "$greeter/.config/kcminputrc"
check "login screen: cursor size"        s grep -qx "cursorSize=$CURSOR_SIZE" "$greeter/.config/kcminputrc"
check "wallpaper package $WP_NAME"       test -f "$img" -a -f "/usr/share/wallpapers/$WP_NAME/metadata.json"
# theme
check "window decoration $DECO"          test -d "/usr/share/aurorae/themes/$DECO"
check "colour scheme $SCHEME"            test -f "/usr/share/color-schemes/$SCHEME.colors"
check "Plasma style $PLASMA"             test -d "/usr/share/plasma/desktoptheme/$PLASMA"
# The theme role strips Colloid's stale stylesheets, which would keep the panel light:
# no SVG may define .ColorScheme-Background more than once.
stale_styles() {
  local f n bad=0
  while IFS= read -r -d '' f; do
    n=$(zcat -f "$f" | grep -c '\.ColorScheme-Background *{')
    (( n > 1 )) && { echo "$f"; bad=1; }
  done < <(find "/usr/share/plasma/desktoptheme/$PLASMA" -name '*.svg*' -print0)
  return "$bad"
}
check "Plasma style: one colour stylesheet per SVG" stale_styles
# Colloid's style icons are left out, so the tray draws Papirus's (decision 34).
check "Plasma style: no icons of its own (tray uses $ICONS)" test ! -e "/usr/share/plasma/desktoptheme/$PLASMA/icons"
check "Global Theme $LNF"                test -f "/usr/share/plasma/look-and-feel/$LNF/metadata.json" -a -f "/usr/share/plasma/look-and-feel/$LNF/contents/defaults"
check "icons $ICONS"                     test -f "/usr/share/icons/$ICONS/index.theme"
check "cursors $CURSOR"                  test -d "/usr/share/icons/$CURSOR/cursors"
check "GTK theme $GTK"                   test -d "/usr/share/themes/$GTK/gtk-3.0"
check "Firefox theme in $FIREFOX_CHROME" test -f "$FIREFOX_CHROME/userChrome.css" -a -f "$FIREFOX_CHROME/Colloid/theme.css"
# plasma_widgets: Panel Colorizer's widget, and its C++ plugin (the top bar's blur)
check "Panel Colorizer widget"           test -f /usr/share/plasma/plasmoids/luisbocanegra.panel.colorizer/metadata.json
check "Panel Colorizer scripts executable" test -x /usr/share/plasma/plasmoids/luisbocanegra.panel.colorizer/contents/ui/tools/gdbus_get_signal.sh
check "Panel Colorizer plugin"           test -f /usr/lib/qt6/qml/org/kde/plasma/panelcolorizer/qmldir
# Not Nixpkgs' build too: Plasma would load that one (plasma.nix adds it by script).
check "Panel Colorizer not from Nix"     test ! -e "$HOME/.nix-profile/share/plasma/plasmoids/luisbocanegra.panel.colorizer"
# user_avatar
check "avatar icon"                      test -f "/var/lib/AccountsService/icons/$USER"
check "avatar entry"                     s grep -qx "Icon=/var/lib/AccountsService/icons/$USER" "/var/lib/AccountsService/users/$USER"
# boot
# shellcheck disable=SC2016  # $f expands in the inner bash
check "zswap off in every boot entry"    s bash -c 'for f in /boot/loader/entries/*.conf; do grep -q "^options.*zswap\.enabled=0" "$f" || { echo "$f"; exit 1; }; done'
# nix
check "Nix daemon socket active"         systemctl is-active nix-daemon.socket
check "Nix flakes enabled"               grep -qx 'experimental-features = nix-command flakes' /etc/nix/nix.conf
# home_manager (written during the switch; colours, icons, panels and wallpaper come at login)
check "qdbus on the PATH (plasma-manager)" command -v qdbus
check "home-manager generation"          test -L "$HOME/.local/state/nix/profiles/home-manager"
check "keyboard layout $KEYBOARD (kxkbrc)" grep -qx "LayoutList=$KEYBOARD" "$HOME/.config/kxkbrc"
check "window buttons on the left"       grep -qx 'ButtonsOnLeft=XIA' "$HOME/.config/kwinrc"
for key in LookAndFeelPackage DefaultLightLookAndFeel DefaultDarkLookAndFeel; do
  check "Global Theme $LNF ($key)"       grep -qx "$key=$LNF" "$HOME/.config/kdeglobals"
done
check "window decoration selected"       grep -qx "theme=__aurorae__svg__$DECO" "$HOME/.config/kwinrc"
check "interface font $FONT $FONT_SIZE"  grep -q "^font=$FONT,$FONT_SIZE," "$HOME/.config/kdeglobals"
for app in dolphinrc katerc arkrc; do
  check "menu bar off ($app)"            grep -qx 'MenuBar=Disabled' "$HOME/.config/$app"
done
check "menu bar off (konsolerc)"         grep -qix 'ShowMenuBarByDefault=false' "$HOME/.config/konsolerc"
check "no login splash (ksplashrc)"     grep -qx 'Engine=none' "$HOME/.config/ksplashrc"
check "magic lamp minimising (kwinrc)"   grep -qx 'magiclampEnabled=true' "$HOME/.config/kwinrc"
check "clipboard history 100 (klipperrc)" grep -qx 'MaxClipItems=100' "$HOME/.config/klipperrc"
check "bank holidays (England and Wales)" grep -qx 'selectedRegions=gb-eaw_en-gb' "$HOME/.config/plasma_calendar_holiday_regions"
check "GTK 3 theme $GTK"                 grep -qx "gtk-theme-name=$GTK" "$HOME/.config/gtk-3.0/settings.ini"
check "GTK 4 settings"                   test -e "$HOME/.config/gtk-4.0/settings.ini"
check "GTK 2 settings"                   test -e "$HOME/.gtkrc-2.0"
ff="$HOME/.config/mozilla/firefox"
check "Firefox profile is the default"   grep -qx "Path=$USER" "$ff/profiles.ini"
check "Firefox profile uses the theme"   test "$(readlink -f "$ff/$USER/chrome")" = "$(readlink -f "$FIREFOX_CHROME")"
check "Firefox loads userChrome.css"     grep -q '"toolkit.legacyUserProfileCustomizations.stylesheets", true' "$ff/$USER/user.js"
check "notices at desktop login"         grep -q '^Exec=/nix/store/.*llangvilla-notices' "$HOME/.config/autostart/llangvilla-notices.desktop"
check "no llangvilla notices pending"    bash -c '! ls /etc/motd.d/llangvilla-* 2>/dev/null'
# login_shell, and the shell (shell.nix) and terminal (terminal.nix)
login_shell() {
  local sh
  sh=$(getent passwd "$USER" | cut -d: -f7)
  [[ $sh == /usr/bin/zsh ]] || { echo "the login shell is ${sh:-unset}"; return 1; }
}
check "login shell is zsh"               login_shell
check "zsh: .zshenv points to ~/.config/zsh" grep -q '/.config/zsh/.zshenv' "$HOME/.zshenv"
check "zsh config parses"                zsh -n "$HOME/.config/zsh/.zshrc"
# An interactive zsh loads Starship, fzf's keys, zoxide, the aliases and the history file.
# shellcheck disable=SC2016  # expands in zsh
zsh_loaded() {
  local out
  out=$(TERM=xterm-256color zsh -i -c 'print -r -- "starship=$STARSHIP_SHELL"; bindkey "^R"; alias ls; whence -w z; print -r -- "histfile=$HISTFILE"' 2>&1)
  if grep -qx 'starship=zsh' <<<"$out" && grep -q fzf-history-widget <<<"$out" \
    && grep -q "ls='\\?eza" <<<"$out" && grep -qx 'z: function' <<<"$out" \
    && grep -qx "histfile=$HOME/.local/state/zsh/history" <<<"$out"; then
    return 0
  fi
  echo "$out"
  return 1
}
check "zsh loads Starship, fzf, zoxide, aliases, history" zsh_loaded
tools() {
  local t missing=()
  for t in starship fzf eza bat fd rg zoxide fastfetch delta; do
    command -v "$t" >/dev/null || missing+=("$t")
  done
  (( ${#missing[@]} == 0 )) || { echo "not on the PATH: ${missing[*]}"; return 1; }
}
check "command-line tools on the PATH"   tools
# home-manager sets delta per command (pager.diff, .log, .show, .blame), not core.pager.
# shellcheck disable=SC2016  # expands in the inner bash
check "git's diff and log pager is delta" bash -c 'for k in pager.diff pager.log; do git config --get "$k" | grep -q delta || { echo "$k: $(git config --get "$k")"; exit 1; }; done'
check "fastfetch runs"                   fastfetch --pipe
# Starship warns on stderr about settings it can't parse.
starship_clean() {
  local out
  out=$(TERM=xterm-256color zsh -i -c 'starship prompt >/dev/null' 2>&1 | grep -E 'WARN|ERROR')
  [[ -z $out ]] || { echo "$out"; return 1; }
}
check "Starship config parses"           starship_clean
konsole=$HOME/.local/share/konsole
check "Konsole default profile"          grep -qx 'DefaultProfile=Colloid.profile' "$HOME/.config/konsolerc"
check "Konsole profile: ColloidDark"     grep -qx 'ColorScheme=ColloidDark' "$konsole/Colloid.profile"
check "Konsole profile: font $MONO_FONT $MONO_SIZE" grep -qx "Font=$MONO_FONT,$MONO_SIZE" "$konsole/Colloid.profile"
check "Konsole scheme: blurred background" grep -qx 'Blur=true' "$konsole/ColloidDark.colorscheme"
scheme_blue() { grep -A1 -x '\[Color4\]' "$konsole/ColloidDark.colorscheme" | grep -qx 'Color=60,132,247'; }
check "Konsole scheme: Colloid blue"     scheme_blue
exit $fails
