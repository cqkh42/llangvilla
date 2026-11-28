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
  # ANSI 0–7, normal: each hue's dark shade.
  normal = [
    background # black: the background
    "e53935" # red
    "4caf50" # green
    "fbc02d" # yellow
    "3c84f7" # blue
    "ab47bc" # magenta: Colloid's purple
    "009688" # cyan: Colloid's teal
    "dddddd" # white: grey-200
  ];
  # ANSI 0–7, bright: each hue's light shade.
  bright = [
    "727272" # black: grey-500 (dim text, autosuggestions)
    "f44336" # red
    "66bb6a" # green
    "ffd600" # yellow
    "5b9bf8" # blue: Plasma's accent
    "ba68c8" # magenta
    "4db6ac" # cyan
    "ffffff" # white
  ];

  channels = hex: lib.genList (i: lib.fromHexString (builtins.substring (2 * i) 2 hex)) 3;
  rgb = hex: lib.concatMapStringsSep "," toString (channels hex);
  # Konsole's faint (dim) shade: 60 % of the colour over the background.
  mix = c: b: toString ((6 * c + 4 * b + 5) / 10);
  bg = channels background;
  faint = hex: lib.concatStringsSep "," (lib.zipListsWith mix (channels hex) bg);

  ansiColour =
    i:
    let
      n = "Color${toString i}";
      colour = builtins.elemAt normal i;
    in
    {
      ${n}.Color = rgb colour;
      "${n}Faint".Color = faint colour;
      "${n}Intense".Color = rgb (builtins.elemAt bright i);
    };
  ansi = lib.mergeAttrsList (lib.genList ansiColour 8);
in
{
  programs.konsole = {
    enable = true;
    defaultProfile = "Colloid";

    customColorSchemes.ColloidDark = lib.recursiveUpdate ansi {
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
