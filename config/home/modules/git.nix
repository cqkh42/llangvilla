# Git: identity and behaviour. The email is GitHub's noreply address, so no
# private address sits in this public repo (docs/decisions.md, 2). Anything
# private (a work email for one repo, credential helpers, tokens) goes in
# ~/.config/git/local, which is untracked and included last so it wins; git
# skips the include when the file doesn't exist.
{
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Jack Cooper-McEwan";
        email = "16924572+cqkh42@users.noreply.github.com";
      };
      init.defaultBranch = "main";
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
