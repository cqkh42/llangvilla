# Git: identity and behaviour. Anything
# private (a work email for one repo, credential helpers, tokens) goes in
# ~/.config/git/local, which is untracked and included last so it wins; git
# skips the include when the file doesn't exist.
{
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Jack Cooper-McEwan";
        email = "jackcooper93@gmail.com";
      };
      # Commit messages and rebase lists only; $EDITOR (shell.nix) stays vim.
      core.editor = "nano";
      init.defaultBranch = "main";
      fetch.prune = true;
      pull.ff = "only";
      push.autoSetupRemote = true;
    };
    includes = [ { path = "~/.config/git/local"; } ];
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
