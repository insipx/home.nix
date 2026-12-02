{
  config,
  lib,
  pkgs,
  ...
}:
{
  # sops-nix replaces PATH when age plugins are configured. On Darwin the
  # installer also needs system tools such as hdiutil to mount secret storage.
  # Workaround for https://github.com/Mic92/sops-nix/issues/957, matching
  # https://github.com/Mic92/sops-nix/pull/959. Remove once our input has that fix.
  sops.environment = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    PATH = lib.mkForce "${lib.makeBinPath config.sops.age.plugins}:/usr/bin:/bin:/usr/sbin:/sbin";
  };
}
