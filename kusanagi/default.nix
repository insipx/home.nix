_: {
  # https://daiderd.com/nix-darwin/manual/index.html
  homebrew = {
    enable = true;
    brews = [
      "gnu-sed"
      "gnupg"
      "gpgme"
      "yubikey-personalization"
      "hopenpgp-tools"
      "ykman"
      "pinentry"
      "pinentry-mac"
    ];
    casks = [
      "firefox@nightly"
      "vimr"
      "hewigovens/tap/jayjay"
      "aldente"
      "docker"
    ];
    onActivation = {
      autoUpdate = true;
      cleanup = "zap";
      # Newer Homebrew refuses `brew bundle --cleanup` without an explicit
      # force flag (it can uninstall formulae/casks). --force restores the
      # prior non-interactive cleanup behavior nix-darwin expects.
      extraFlags = [ "--force" ];
    };
  };
}
