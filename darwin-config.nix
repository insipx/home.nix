{ config, pkgs, ... }:

let
  username = config.my.username;
in
{
  imports = [ ./temporary_fixes.nix ];

  # List packages installed in system profile. To search by name, run:
  # $ nix-env -qaP | grep wget
  environment.systemPackages = with pkgs; [
    git
    betterdisplay
  ];
  ids.gids.nixbld = 350;

  services.openssh = {
    enable = true;
    extraConfig = ''
      PasswordAuthentication no
      KbdInteractiveAuthentication no
      ChallengeResponseAuthentication no
      UsePAM no
    '';
  };
  # tanjiro as an x86_64-linux remote builder. Lives here rather than
  # common.nix so tanjiro does not list itself. The daemon sshes as root,
  # which has no ~/.ssh on macOS, so reuse the host key; its .pub is in
  # users.users.builder.openssh.authorizedKeys on tanjiro (linux/default.nix).
  nix.buildMachines = [
    {
      hostName = "tanjiro";
      system = "x86_64-linux";
      sshUser = "builder";
      sshKey = "/etc/ssh/ssh_host_ed25519_key";
      protocol = "ssh-ng";
      maxJobs = 16;
      speedFactor = 50;
      supportedFeatures = [
        "nixos-test"
        "benchmark"
        "big-parallel"
        "kvm"
      ];
    }
  ];
  programs = {
    ssh.knownHosts.tanjiro = {
      hostNames = [ "tanjiro" ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOeFXTgCo4fPLJE41dg1+gDmaw9dc2p1vn3JfxAXhVFf";
    };
    zsh.enable = true; # default shell on catalina
    fish = {
      enable = true;
    };
    # Set Git commit hash for darwin-version.
    # system.configurationRevision = config.system.flakeRevision;
    shadow-nvim = {
      enable = true;
      font = "Berkeley Mono Condensed";
      font-size = 16;
    };
  };

  users.users."${username}" = {
    home = "/Users/${username}";
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILUArrr4oix6p/bSjeuXKi2crVzsuSqSYoz//YJMsTlo cardno:22_670_852"
    ];
  };
  users.users.nixbuilder = {
    home = "/Users/nixbuilder";
    description = "Nix Remote Builder Account";
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOIPrcoSB8P1OImd7wxZ7TqW4QQ02JQ4aIhpbtaOmweC root@tanjiro"
    ];
  };

  # The platform the configuration will be used on.
  nixpkgs.hostPlatform = "aarch64-darwin";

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
      "hewigovens/tap/jayjay"
      "aldente"
      "docker-desktop"
      "bitwarden"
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
  # xcodebuild from a /nix/store Xcode dlopens plugins linked against
  # /Library/Developer PrivateFrameworks (Xcode first-launch content);
  # libxmtp's xcframework derivations request it via __impureHostDeps.
  nix.settings.allowed-impure-host-deps = [
    "/bin/sh"
    "/dev"
    "/usr/lib"
    "/System/Library"
    "/Library/Developer/PrivateFrameworks"
  ];

  # Used for backwards compatibility, please read the changelog before changing.
  # $ darwin-rebuild changelog
  system.stateVersion = 4;

}
