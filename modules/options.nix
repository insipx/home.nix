{ lib, ... }: {
  options.my = {
    username = lib.mkOption { type = lib.types.str; };
    remoteBuilders.enable = lib.mkEnableOption "remote builders";
    ageKey = lib.mkOption { type = lib.types.str; };
  };
}
