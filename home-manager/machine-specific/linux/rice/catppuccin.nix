{ ... }: {

  catppuccin = {
    flavor = "mocha";
    # Keep the explicit Mocha border colors in hypr.nix rather than injecting
    # another Hyprland theme into the generated Lua config.
    hyprland.enable = false;
    spotify-player.enable = true;
    eza.enable = true;
    fish.enable = true;
  };
}
