# Konsole (docs/design.md, "Terminal"): a Colloid dark colour scheme and the default
# profile, which Dolphin's and Kate's terminal panels use too. The menu bar is off in
# apps.nix. Colloid ships no Konsole scheme, so this one is built from Colloid's own
# palette (Colloid-gtk-theme, src/sass/_color-palette-default.scss): each hue's dark
# shade is the normal ANSI colour and its light shade the bright one. Tools in the
# terminal (Starship, fzf, ls) use the ANSI names, so this is their one palette.
{ lib, ... }:
let
  theme = builtins.fromJSON (builtins.readFile ../theme.json);

  # The window colour of ColloidDark.colors (grey-700) and its text colour.
  background = "2c2c2c";
  foreground = "dedede";
  # ANSI 0–7: [ normal bright ].
  colours = [
    [ background "727272" ] # black: the background, grey-500 (dim text, autosuggestions)
    [ "e53935" "f44336" ] # red
    [ "4caf50" "66bb6a" ] # green
    [ "fbc02d" "ffd600" ] # yellow
    [ "3c84f7" "5b9bf8" ] # blue (the bright one is Plasma's accent)
    [ "ab47bc" "ba68c8" ] # magenta: Colloid's purple
    [ "009688" "4db6ac" ] # cyan: Colloid's teal
    [ "dddddd" "ffffff" ] # white: grey-200, white
  ];

  channels = hex: map (i: lib.fromHexString (builtins.substring i 2 hex)) [ 0 2 4 ];
  rgb = hex: lib.concatMapStringsSep "," toString (channels hex);
  # Konsole's faint (dim) shade: 60 % of the colour over the background.
  faint =
    hex:
    lib.concatStringsSep "," (
      lib.zipListsWith (c: b: toString ((6 * c + 4 * b + 5) / 10)) (channels hex) (channels background)
    );

  ansi = lib.foldl' lib.recursiveUpdate { } (
    lib.imap0 (i: pair: {
      "Color${toString i}".Color = rgb (builtins.elemAt pair 0);
      "Color${toString i}Faint".Color = faint (builtins.elemAt pair 0);
      "Color${toString i}Intense".Color = rgb (builtins.elemAt pair 1);
    }) colours
  );
in
{
  programs.konsole = {
    enable = true;
    defaultProfile = "Colloid";

    customColorSchemes.ColloidDark = ansi // {
      General = {
        Description = "Colloid Dark";
        # Slightly see-through, with Plasma's blur behind it, like the top bar.
        Opacity = 0.85;
        Blur = true;
      };
      Background.Color = rgb background;
      BackgroundFaint.Color = rgb background;
      BackgroundIntense.Color = rgb background;
      Foreground.Color = rgb foreground;
      ForegroundFaint.Color = "136,136,136"; # ColloidDark.colors' inactive text
      ForegroundIntense.Color = rgb "ffffff";
    };

    profiles.Colloid = {
      colorScheme = "ColloidDark";
      font = {
        name = theme.monoFont.family;
        size = theme.monoFont.size;
      };
      # No command: Konsole runs the login shell (zsh, Ansible's login_shell role).
      extraConfig = {
        General = {
          TerminalMargin = 12;
          LocalTabTitleFormat = "%d"; # the current folder, not "zsh"
        };
        "Cursor Options" = {
          CursorShape = 1; # I-beam
          UseCustomCursorColor = true;
          CustomCursorColor = rgb "5b9bf8"; # the accent
        };
        "Terminal Features".BlinkingCursorEnabled = true;
        Scrolling.HistoryMode = 2; # unlimited (Konsole keeps it on disk)
      };
    };

    # Konsole's default, set so it stays: a tab bar only with two or more tabs.
    extraConfig.TabBar.TabBarVisibility = "ShowTabBarWhenNeeded";
  };
}
