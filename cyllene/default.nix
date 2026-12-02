{ config, lib, ... }:
let
  username = config.my.username;
  home = config.users.users.${username}.home;
  ollama = config.home-manager.users.${username}.services.ollama;
in
{
  imports = [ ./qwen3-tts.nix ];

  # Start at boot, even without a GUI login. Keep the existing package and
  # models in the user's home, but prevent the login agent competing for its port.
  home-manager.users.${username} = {
    # Serve the HTTP API on the LAN using Ollama's default TCP port (11434).
    services.ollama.host = "0.0.0.0";
    launchd.agents.ollama.enable = lib.mkForce false;
  };
  launchd.daemons.ollama = {
    command = "${lib.getExe ollama.package} serve";
    environment = ollama.environmentVariables // {
      HOME = home;
      OLLAMA_HOST = "${ollama.host}:${toString ollama.port}";
    };
    serviceConfig = {
      UserName = username;
      WorkingDirectory = home;
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${home}/Library/Logs/ollama.log";
      StandardErrorPath = "${home}/Library/Logs/ollama.log";
    };
  };

  power.sleep.computer = "never";
  # Custom pmset commands can be injected via activation scripts
  system.activationScripts.postActivation.text = ''
    # macOS Remote Login uses this access group in addition to SSH keys.
    /usr/sbin/dseditgroup -o edit -a nixbuilder -t user com.apple.access_ssh
    echo "Configuring server power management..."
    sudo pmset -a sleep 0 disksleep 0 tcpkeepalive 1 womp 1 powernap 0 autorestart 1
  '';
}
