_: {
  system.defaults.smc.disableMacBookToDisplaySleep = true;
  # Custom pmset commands can be injected via activation scripts
  system.activationScripts.postActivation.text = ''
    echo "Configuring server power management..."
    sudo pmset -a sleep 0 disksleep 0 tcpkeepalive 1 womp 1 powernap 0 autorestart 1
  '';
}
