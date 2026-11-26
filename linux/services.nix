{
  lib,
  pkgs,
  ...
}:
{

  services = {
    flatpak.enable = true;
    avahi.enable = true;
    # Lives here rather than common.nix because nix-darwin has no
    # services.ollama module at all, so defining it there breaks evaluation of
    # the cyllene/kusanagi configurations. home-manager's services.ollama does
    # cover darwin (launchd.agents.ollama), but it offers no loadModels or
    # package options, so this stays NixOS-side.
    ollama = {
      enable = true;
      loadModels = [ "gemma4:e4b" ];
      package = pkgs.ollama-cuda;
    };
    chrony = {
      enable = true;
      enableNTS = true;
      servers = [
        "time.cloudflare.com"
        "ohio.time.system76.com"
      ];
    };
    resolved = {
      enable = true;
      settings.Resolve.DNSOverTLS = "opportunistic";
    };

    displayManager.lemurs = {
      enable = true;
      # Upstream PR #261 fixes session loss on resume; nixpkgs still ships 0.4.0.
      # Drop this pin once nixpkgs includes the fix.
      package = pkgs.lemurs.overrideAttrs (
        final: _old: {
          src = pkgs.fetchFromGitHub {
            owner = "coastalwhite";
            repo = "lemurs";
            rev = "966a06197243d559a9b44a2e49f9b9f9e7f307ed";
            hash = "sha256-rx6HgSCkR0eYh+wO7t9M93Ek8BhaYdA0QvfwrGNfIss=";
          };
          cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
            inherit (final) src;
            hash = "sha256-7mSzw1pkejMeEnvYzTaleR7wJtPIIHlw7/Rm9GqTWjQ=";
          };
        }
      );
      settings.environment_switcher.include_tty_shell = true;
    };
    seatd.enable = true;
    printing.enable = true;
    udev = {
      extraRules = ''
        ACTION=="add", SUBSYSTEM=="usb", TEST=="power/control", ATTR{power/control}="on"
        ACTION=="add", SUBSYSTEM=="usb", TEST=="power/autosuspend" ATTR{power/autosuspend}="0"
        ACTION=="add", SUBSYSTEM=="usb", TEST=="power/autosuspend_delay_ms" ATTR{power/autosuspend_delay_ms}="0"
        # our Hyprland session runs under seatd and never attaches to a logind
        # seat, so the uaccess tag from libfido2's rules grants nothing; give
        # FIDO tokens (webauthn hidraw interface) to the seat group instead
        SUBSYSTEM=="hidraw", ENV{ID_FIDO_TOKEN}=="1", GROUP="seat", MODE="0660"
        SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", GROUP="seat", MODE="0660", TAG+="uaccess"
        # The Keebart Sofle uses its hardware serial on the Raw HID interface.
        SUBSYSTEM=="hidraw", ENV{ID_SERIAL}=="Keebart_Sofle_Choc_Pro_E46728179F3C2231", ENV{ID_USB_INTERFACE_NUM}=="01", GROUP="seat", MODE="0660"
      '';
      packages = [
        pkgs.yubikey-personalization
        pkgs.libfido2
      ];
    };
    pcscd.enable = true;
    # sound
    pipewire = {
      enable = true;
      pulse.enable = true;
      audio.enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      wireplumber.enable = true;
      extraConfig.pipewire."10-sample-rate" = {
        "context.properties" = {
          "default.clock.rate" = 192000;
          "default.clock.allowed-rates" = [ 192000 ];
        };
      };
    };
    # Maybe want to enable in the future
    # Enable the OpenSSH daemon.
    openssh.enable = true;
    # Execute shebangs like on normal linux (i.e #!/bin/bash)
    envfs.enable = true;
  };

  # A recent nixpkgs bump broke the s6-notify bridge in the stock seatd unit: seatd
  # 0.9.3 starts fine ("seatd started") but its Type=notify readiness never reaches
  # systemd, so systemd kills it on a 90s start-timeout loop. libseat then can't reach
  # a seat (the lemurs wayland session is registered seatless in logind), aquamarine
  # spins "Couldn't dispatch libseat events" forever, Hyprland melts and xdph crashes
  # in teardown. Run seatd directly with Type=exec so systemd treats exec as ready.
  systemd.services.seatd.serviceConfig = {
    Type = lib.mkForce "exec";
    ExecStart = lib.mkForce "${pkgs.seatd}/bin/seatd -u root -g seat -l info";
  };

  # services custom config
  environment = {
    etc."lemurs/wayland/Hypr" = {
      mode = "0755";
      enable = true;
      text = ''
        #! /bin/sh
        exec ${lib.getExe pkgs.hyprland}
      '';
    };
    etc."lemurs/wayland/Gamez" = {
      mode = "0755";
      enable = true;
      text = ''
        #!/usr/bin/env bash
        set -xeuo pipefail

        gamescopeArgs=(
            --adaptive-sync # VRR support
            --hdr-enabled
            --mangoapp # performance overlay
            --fullscreen
            --nested-refresh 240
            --expose-wayland
            --force-grab-cursor
            --rt
            --steam
        )
        steamArgs=(
            -pipewire-dmabuf
            -tenfoot
        )
        mangoConfig=(
            cpu_temp
            gpu_temp
            ram
            vram
        )
        mangoVars=(
            MANGOHUD=1
            MANGOHUD_CONFIG="$(IFS=,; echo "''${mangoConfig[*]}")"
        )

        export "''${mangoVars[@]}"
        exec gamescope "''${gamescopeArgs[@]}" -- steam "''${steamArgs[@]}"
      '';
    };
  };
}
