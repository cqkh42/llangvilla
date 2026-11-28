# Git: behaviour only. Identity (user.name, user.email) is added when the
# dotfiles work starts, so nothing personal sits in this repo by default.
{
  programs.git = {
    enable = true;
    settings = {
      init.defaultBranch = "main";
      pull.ff = "only";
      push.autoSetupRemote = true;
    };
  };

  # Diffs, logs and blame through delta: syntax highlighting (the terminal's ANSI
  # colours, like bat), line numbers, and n/N to jump between files.
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      syntax-theme = "ansi";
      line-numbers = true;
      navigate = true;
    };
  };
}
