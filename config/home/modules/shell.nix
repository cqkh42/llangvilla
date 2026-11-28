# The shell (docs/design.md, "Terminal"): zsh with Starship's prompt, fzf and
# modern command-line tools (eza, bat, fd, ripgrep, zoxide, fastfetch). zsh
# itself comes from pacman and Ansible's login_shell role makes it the login shell;
# this module writes its config. bash stays configured the same way as a fallback
# (TTYs, rescue, root's sudo -i keeps root's own). Colours are the terminal's ANSI
# ones, from the Konsole scheme (terminal.nix). Starship's glyphs need the Nerd Font.
{ config, lib, ... }:
let
  # Starship's blocks: text in black (the background colour) on a bright colour.
  block = colour: "fg:black bg:${colour}";
in
{
  home.sessionVariables = {
    # vim until the editor is chosen (#15). For git, sudoedit and Ctrl+X Ctrl+E.
    EDITOR = "vim";
    VISUAL = "vim";
    # Man pages through bat: headings, options and examples in colour.
    MANPAGER = "sh -c 'col -bx | bat --language man --plain'";
    MANROFFOPT = "-c";
  };

  # Both shells. ls, la, lt and lla are eza's (below); grep and friends get the
  # colours Arch's stock .bashrc gave them.
  home.shellAliases = {
    ll = "eza -la";
    grep = "grep --color=auto";
    diff = "diff --color=auto";
    ip = "ip -color=auto";
  };

  # LS_COLORS from coreutils' defaults, which use the ANSI colours; zsh's completion
  # menu reads it too.
  programs.dircolors.enable = true;

  programs.zsh = {
    enable = true;
    package = null; # pacman's zsh (login_shell role)
    # ~/.zshenv only points here.
    dotDir = "${config.xdg.configHome}/zsh";

    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    historySubstringSearch = {
      enable = true;
      # Up and Down, in both of the modes Konsole sends them in.
      searchUpKey = [
        "^[[A"
        "^[OA"
      ];
      searchDownKey = [
        "^[[B"
        "^[OB"
      ];
    };
    defaultKeymap = "emacs";

    history = {
      size = 50000;
      save = 50000;
      # zsh doesn't create the directory: xdg.stateFile below does.
      path = "${config.xdg.stateHome}/zsh/history";
      share = true; # live between open tabs
      ignoreAllDups = true;
      expireDuplicatesFirst = true;
      ignoreSpace = true; # a command starting with a space isn't saved
    };

    initContent = ''
      # Keys zsh's emacs map leaves unbound (bash gets them from readline's inputrc).
      bindkey '^[[1;5C' forward-word         # Ctrl+Right
      bindkey '^[[1;5D' backward-word        # Ctrl+Left
      bindkey '^[[H' beginning-of-line       # Home
      bindkey '^[OH' beginning-of-line
      bindkey '^[[1~' beginning-of-line
      bindkey '^[[F' end-of-line             # End
      bindkey '^[OF' end-of-line
      bindkey '^[[4~' end-of-line
      bindkey '^[[3~' delete-char            # Delete
      bindkey '^[[3;5~' kill-word            # Ctrl+Delete
      bindkey '^H' backward-kill-word        # Ctrl+Backspace
      bindkey '^[[Z' reverse-menu-complete   # Shift+Tab
      autoload -Uz edit-command-line && zle -N edit-command-line
      bindkey '^X^E' edit-command-line       # the command line in $EDITOR
      # Word keys stop at slashes, so Ctrl+Backspace takes one part of a path.
      WORDCHARS=''${WORDCHARS//\/}

      # Completion: case-insensitive, in a menu you can move through, coloured
      # like ls.
      zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
      zstyle ':completion:*' menu select
      zstyle ':completion:*' list-colors ''${(s.:.)LS_COLORS}

      # fastfetch in a new Konsole window or tab only (programs.fastfetch below).
      if [[ $(</proc/$PPID/comm) == konsole ]]; then fastfetch; fi
    '';
  };

  xdg.stateFile."zsh/.keep".text = "";

  # Fallback: the same aliases, prompt and fzf keys (their bash integrations).
  programs.bash = {
    enable = true;
    historyControl = [
      "ignoredups"
      "erasedups"
    ];
  };

  # Ctrl+R history, Ctrl+T files, Alt+C folders. --color=16: the terminal's ANSI
  # colours instead of fzf's own 256-colour scheme. Files and folders come from fd,
  # so they include dotfiles but skip .git and whatever .gitignore lists.
  programs.fzf = {
    enable = true;
    defaultCommand = "fd --type f --hidden --exclude .git --strip-cwd-prefix";
    fileWidget.command = "fd --type f --hidden --exclude .git --strip-cwd-prefix";
    changeDirWidget.command = "fd --type d --hidden --exclude .git --strip-cwd-prefix";
    defaultOptions = [
      "--color=16"
      "--height=40%"
      "--layout=reverse"
      "--border"
    ];
  };

  # ls with colours (LS_COLORS), Nerd Font icons, each file's git status, folders
  # first. Its aliases: ls, la, lt (a tree), lla; ll is above.
  programs.eza = {
    enable = true;
    icons = "auto";
    git = true;
    extraOptions = [ "--group-directories-first" ];
  };

  # cat with syntax highlighting; "ansi" uses the terminal's colours.
  programs.bat = {
    enable = true;
    config.theme = "ansi";
  };

  programs.fd.enable = true;
  programs.ripgrep = {
    enable = true;
    arguments = [ "--smart-case" ]; # case-insensitive unless the pattern has capitals
  };

  # z <part of a path> jumps to the folder you use most that matches; zi picks with fzf.
  programs.zoxide.enable = true;

  # archey's successor: the Arch logo and the machine's details, shown in a new
  # Konsole window or tab (its shell's parent is konsole), not in Dolphin's or
  # Kate's terminal panels, nested shells or SSH.
  programs.fastfetch = {
    enable = true;
    settings = {
      logo.padding.right = 2;
      display.separator = "  ";
      modules = [
        "title"
        "separator"
        "os"
        "host"
        "kernel"
        "uptime"
        "packages"
        "shell"
        "de"
        "wm"
        "theme"
        "icons"
        "font"
        "terminal"
        "cpu"
        "gpu"
        "memory"
        "disk"
        "break"
        "colors"
      ];
    };
  };

  # Two lines: powerline blocks, then the ❯ (red after a failure). Each block
  # ends in an arrow on the terminal's background, so any of them can be missing:
  # directory (always), git, Nix shell, duration (over 2 s), exit code.
  programs.starship = {
    enable = true;
    settings = {
      format = lib.concatStrings [
        "[](fg:bright-blue)$directory[](fg:bright-blue)"
        "($git_branch$git_status[](fg:bright-purple))"
        "($nix_shell[](fg:bright-cyan))"
        "($cmd_duration[](fg:bright-yellow))"
        "($status[](fg:bright-red))"
        "$line_break$character"
      ];

      directory = {
        style = block "bright-blue";
        read_only_style = block "bright-blue";
        format = "[ $path]($style)[$read_only]($read_only_style)[ ]($style)";
        read_only = " 󰌾";
      };
      git_branch = {
        style = block "bright-purple";
        symbol = " ";
        format = "[ $symbol$branch ]($style)";
      };
      git_status = {
        style = block "bright-purple";
        format = "([$all_status$ahead_behind ]($style))";
      };
      nix_shell = {
        style = block "bright-cyan";
        symbol = " ";
        format = "[ $symbol$state( $name) ]($style)";
      };
      cmd_duration = {
        style = block "bright-yellow";
        min_time = 2000;
        format = "[ 󰔟 $duration ]($style)";
      };
      status = {
        disabled = false;
        style = block "bright-red";
        format = "[ ✗ $status ]($style)";
      };
      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
      };
    };
  };
}
