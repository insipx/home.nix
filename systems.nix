{ withSystem, inputs, ... }:
{
  perSystem =
    {
      system,
      inputs',
      ...
    }:
    let
      override = final: prev: {
        jujutsu = prev.jujutsu.overrideAttrs {
          doCheck = false;
        };
        inherit (inputs'.hy3.packages) hy3;
      };
    in
    {
      imports = [ ./scripts ];
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = with inputs; [
          shadow-nvim.overlays.default
          # inputs.mozilla.overlays.firefox
          fenix.overlays.default
          # inputs.rustowl.overlays.default
          # inputs.hyprland.overlays.hyprland-packages
          # inputs.hyprland.overlays.hyprland-extras
          rust-overlay.overlays.default
          jujutsu.overlays.default
          environments.overlays.default
          unfree.overlays.default
          llm-agents.overlays.shared-nixpkgs
          mcp-servers.overlays.default
          override
        ];
        config = {
          allowUnfree = true;
        };
      };
    };
  flake =
    let
      darwinCommon = [
        inputs.catppuccin.homeModules.catppuccin
        ./home-manager
        ./home-manager/machine-specific/mac
      ];
    in
    {
      nixosConfigurations.tanjiro =
        let
          options = {
            my = {
              username = "insipx";
              remoteBuilders.enable = true;
              ageKey = "/etc/nixos/keys/age-yubikey-identity-e5e2e0d8.txt";
            };
          };
        in
        inputs.nixpkgs.lib.nixosSystem rec {
          system = "x86_64-linux";
          modules = with inputs; [
            inputs.lanzaboote.nixosModules.lanzaboote
            disko.nixosModules.disko
            # common.nix both defines sops.secrets and reads
            # config.sops.secrets.nixGithubNetrc.path, so the NixOS sops module
            # has to be here. It used to arrive transitively via jupiter-secrets;
            # the darwin hosts import darwinModules.sops directly for the same
            # reason.
            sops-nix.nixosModules.sops
            ./linux
            ./cachix.nix
            ./common.nix
            ./sops
            ./modules/options.nix
            options
            home-manager.nixosModules.home-manager
            inputs.catppuccin.nixosModules.default
            inputs.shadow-nvim.nixosModules.default
            inputs.noctalia.nixosModules.default
            {
              programs.hyprland.package = inputs.hyprland.packages.${system}.hyprland;
              programs.hyprland.portalPackage = inputs.hyprland.packages.${system}.xdg-desktop-portal-hyprland;
              programs.hyprlock.package = inputs.hyprlock.packages.${system}.hyprlock;
              home-manager = {
                sharedModules = [
                  inputs.sops-nix.homeModules.sops
                  ./modules/options.nix
                ];
                useGlobalPkgs = true;
                useUserPackages = true;
                # first firefox activation clobbers the imperative profiles.ini;
                # back up instead of failing
                backupFileExtension = "backup";
                users.insipx =
                  { ... }:
                  {
                    imports = [
                      inputs.noctalia.homeModules.default
                      inputs.catppuccin.homeModules.catppuccin
                      inputs.hyprland.homeManagerModules.default
                      inputs.textfox.homeManagerModules.default
                      options
                      ./home-manager
                      ./home-manager/machine-specific/linux
                    ];
                  };
                extraSpecialArgs = { inherit inputs; };
              };
            }
            # inputs.nixpkgs.nixosModules.readOnlyPkgs
            (
              { config, ... }:
              {
                # Use the configured pkgs from perSystem
                nixpkgs.pkgs = withSystem config.nixpkgs.hostPlatform.system (
                  { pkgs, ... }: # perSystem module arguments
                  pkgs
                );
              }
            )
          ];
          specialArgs = {
            inherit inputs;
          };
        };
      nixosConfigurations.arm64Builder = inputs.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          {
            nixpkgs = {
              config = {
                allowUnfree = true;
              };
            };
          }
          (
            { pkgs, modulesPath, ... }:
            {
              users.users.insipx = {
                isNormalUser = true;
                extraGroups = [ "wheel" ];
                openssh.authorizedKeys.keys = [
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILUArrr4oix6p/bSjeuXKi2crVzsuSqSYoz//YJMsTlo cardno:14_836_775"
                ];
                packages = with pkgs; [
                  tree
                ];
              };
              users.users.nixremote = {
                isNormalUser = true;
                packages = with pkgs; [
                  tree
                ];
                openssh.authorizedKeys.keys = [
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOIPrcoSB8P1OImd7wxZ7TqW4QQ02JQ4aIhpbtaOmweC root@tanjiro"
                  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP7YtvrqIK6wGvf1usTeTtegPM7iaxhnXXHYEmr4GMsw root@kusanagi"
                ];
              };
              security.sudo.wheelNeedsPassword = false;
              boot.loader.grub.configurationLimit = 2;
              nix.gc = {
                automatic = true;
                options = "--delete-older-than 7d";
              };
              nix.settings = {
                experimental-features = [
                  "nix-command"
                  "flakes"
                ];
                trusted-users = [
                  "root"
                  "nixremote"
                  "insipx"
                ];
                system-features = [
                  "nixos-test"
                  "benchmark"
                  "big-parallel"
                  "kvm"
                ];
                substituters = [
                  "https://cache.nixos.org"
                  "https://insipx.cachix.org"
                ];
                trusted-public-keys = [
                  "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
                  "insipx.cachix.org-1:JMvQq3zItXN5AO7VfPUAILAwMXQrzQ78rLoQTktWs14="
                ];
                post-build-hook = pkgs.writeShellScript "upload-to-cachix" ''
                  set -eu
                  set -f # disable globbing
                  export IFS=' '
                  echo "Uploading paths" $OUT_PATHS
                  exec ${pkgs.cachix}/bin/cachix push insipx $OUT_PATHS
                '';
              };
              networking.hostName = "nixos-builder-arm64";

              imports = [
                (modulesPath + "/virtualisation/amazon-image.nix")
              ];
              services.openssh = {
                enable = true;
              };
              networking.firewall.allowedTCPPorts = [
                22
              ];

              environment.systemPackages = with pkgs; [
                cachix
                git
                ghostty.terminfo
                htop
              ];
            }
          )
        ];
      };
      darwinConfigurations.cyllene =
        let
          options.my = {
            username = "insipx";
            remoteBuilders.enable = true;
            ageKey = "/Users/insipx/Library/Application Support/sops/age/keys.txt";
          };
        in
        inputs.nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          modules = with inputs; [
            ./modules/options.nix
            ./darwin-config.nix
            ./common.nix
            ./cachix.nix
            ./sops
            ./cyllene
            options
            home-manager.darwinModules.home-manager
            sops-nix.darwinModules.sops
            shadow-nvim.darwinModules.shadow-nvim
            ({ config, ... }: {
              home-manager = {
                sharedModules = [
                  inputs.sops-nix.homeManagerModules.sops
                  ./modules/options.nix
                ];
                useGlobalPkgs = true;
                useUserPackages = true;
                users."${config.my.username}" = _: { imports = [ options ] ++ darwinCommon; };
                extraSpecialArgs = { inherit inputs; };
              };
              system.primaryUser = config.my.username;
              nix.settings.trusted-users = [
                "root"
                "nixbuilder"
                config.my.username
              ];
            })
            (
              { config, ... }:
              {
                # Use the configured pkgs from perSystem
                nixpkgs.pkgs = withSystem config.nixpkgs.hostPlatform.system (
                  { pkgs, ... }: # perSystem module arguments
                  pkgs
                );
              }
            )
          ];
          specialArgs = {
            inherit inputs;
          };
        };
      darwinConfigurations.kusanagi =
        let
          options = {
            my = {
              username = "andrewplaza";
              remoteBuilders.enable = true;
              my.ageKey = "/etc/nixos/keys/age-yubi-kusanagi.txt";
            };
          };
        in
        inputs.nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          modules = with inputs; [
            ./modules/options.nix
            ./darwin-config.nix
            ./common.nix
            ./cachix.nix
            ./sops
            options
            home-manager.darwinModules.home-manager
            sops-nix.darwinModules.sops
            shadow-nvim.darwinModules.shadow-nvim
            ({ config, ... }: {
              system.primaryUser = config.my.username;
              nix.settings.trusted-users = [
                "root"
                "nixbuilder"
                config.my.username
              ];
            })
            {
              home-manager = {
                sharedModules = [
                  inputs.sops-nix.homeManagerModules.sops
                ];
                useGlobalPkgs = true;
                useUserPackages = true;
                users.andrewplaza = _: { imports = [ options ] ++ darwinCommon; };
                extraSpecialArgs = { inherit inputs; };
              };
            }
            (
              { config, ... }:
              {
                # Use the configured pkgs from perSystem
                nixpkgs.pkgs = withSystem config.nixpkgs.hostPlatform.system (
                  { pkgs, ... }: # perSystem module arguments
                  pkgs
                );
              }
            )
          ];
          specialArgs = {
            inherit inputs;
          };
        };
    };
}
