_: {
  power.sleep.computer = "never";
  # Custom pmset commands can be injected via activation scripts
  system.activationScripts.postActivation.text = ''
    # macOS Remote Login uses this access group in addition to SSH keys.
    /usr/sbin/dseditgroup -o edit -a nixbuilder -t user com.apple.access_ssh
    echo "Configuring server power management..."
    sudo pmset -a sleep 0 disksleep 0 tcpkeepalive 1 womp 1 powernap 0 autorestart 1
  '';
}
