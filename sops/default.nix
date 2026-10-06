{
  config,
  pkgs,
  ...
}:

let
  username = config.my.username;
  role = if pkgs.stdenv.hostPlatform.isLinux then config.users.users.insipx.group else "staff";
in
{
  sops = {
    defaultSopsFile = ./../secrets/env.yaml;
    age = {
      plugins = [ pkgs.age-plugin-yubikey ];
      keyFile = config.my.ageKey;
      generateKey = false;
    };
    secrets = {
      languagetool_api_key = {
        owner = config.users.users."${username}".name;
        mode = "0400";
        path = "${config.users.users."${username}".home}/.config/neovim-secrets/languagetool";
      };
      nixAccessTokens = {
        mode = "0440";
        owner = username;
        group = role;
      };
      nixAccessTokensClassic = {
        mode = "0440";
        owner = config.users.users."${username}".name;
      };
      nixGithubNetrc = {
        mode = "0440";
        owner = "${username}";
        group = role;
      };
    };
  };

  nix.settings.netrc-file = config.sops.secrets.nixGithubNetrc.path;
}
