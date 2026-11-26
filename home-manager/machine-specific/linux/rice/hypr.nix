{ pkgs, lib, ... }:
let
  lua = lib.generators.mkLuaInline;
  bind = keys: dispatcher: {
    _args = [
      keys
      (lua dispatcher)
    ];
  };
  exec = keys: command: bind keys "hl.dsp.exec_cmd(${builtins.toJSON command})";
  runLauncher = pkgs.writeShellScript "tofi-run-launcher" ''
    command="$(${pkgs.tofi}/bin/tofi-run)" || exit 0
    [ -n "$command" ] || exit 0
    exec ${pkgs.bash}/bin/bash -c "$command"
  '';
  # Plugins load after config parsing. Resolve their factories on keypress so
  # the initial config load does not index a namespace that is still absent.
  hy3Bind = keys: dispatcher: bind keys "function() ${dispatcher}() end";
in
{
  # clipse clipboard listener as a proper user service instead of Hyprland exec-once
  # (exec-once died and never recovered, so V opened the picker but the daemon wasn't
  # capturing/serving). Restart=always keeps it alive across compositor restarts.
  systemd.user.services.clipse = {
    Unit = {
      Description = "clipse clipboard manager listener";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      # -listen self-daemonizes (parent exits immediately), which made systemd think
      # the service died and respawn it forever, each fork killing the previous and
      # racing any open TUI. -listen-shell runs the monitor in the foreground so
      # systemd can supervise it as one stable process.
      ExecStartPre = "-${pkgs.clipse}/bin/clipse -kill";
      ExecStart = "${pkgs.clipse}/bin/clipse -listen-shell";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    plugins = [ pkgs.hy3 ];
    # Define curves before the animation calls that reference them.
    importantPrefixes = [
      "env"
      "monitor"
      "config"
      "curve"
    ];
    settings = {
      monitor = {
        output = "DP-1";
        mode = "highrr";
        position = "0x0";
        scale = 1;
      };
      config = {
        misc = {
          vrr = 2;
          disable_hyprland_logo = true;
          disable_splash_rendering = true;
        };
        ecosystem = {
          no_update_news = true;
          no_donation_nag = true;
        };
        render.direct_scanout = 2;
        debug.vfr = true;
        cursor = {
          no_hardware_cursors = 2;
          use_cpu_buffer = 2;
        };
        general = {
          gaps_in = 5;
          gaps_out = 20;
          border_size = 2;
          resize_on_border = true;
          allow_tearing = true;
          layout = "hy3";
          # Catppuccin Mocha gradient border and dim inactive border.
          col.active_border = {
            colors = [
              "rgba(cba6f7ee)"
              "rgba(89b4faee)"
            ];
            angle = 45;
          };
          col.inactive_border = "rgba(313244aa)";
        };
        animations.enabled = true;
        decoration = {
          rounding = 20;
          rounding_power = 2;
          active_opacity = 1.0;
          inactive_opacity = 1.0;
          shadow = {
            enabled = true;
            range = 4;
            render_power = 3;
            color = "rgba(1a1a1aee)";
          };
          blur = {
            enabled = true;
            size = 3;
            passes = 1;
            vibrancy = 0.1696;
          };
        };
      };
      env =
        lib.mapAttrsToList
          (name: value: {
            _args = [
              name
              value
            ];
          })
          {
            LIBVA_DRIVER_NAME = "nvidia";
            NVD_BACKEND = "direct";
            __GLX_VENDOR_LIBRARY_NAME = "nvidia";
            GBM_BACKEND = "nvidia-drm";
            XDG_SESSION_TYPE = "wayland";
            NODE_EXTRA_CA_CERTS = "/etc/volos.crt";
            TZDIR = "/etc/zoneinfo";
          };
      bind = [
        (exec "SUPER + RETURN" "ghostty")
        (bind "SUPER + Q" "hl.dsp.window.close()")
        (bind "SUPER + M" "hl.dsp.exit()")
        (exec "SUPER + E" "ghostty -e yazi")
        (exec "SUPER + R" "tofi-drun --drun-launch=true")
        (exec "SUPER + D" "${runLauncher}")
        (hy3Bind "SUPER + J" ''hl.plugin.hy3.make_group("opposite", { toggle = true })'')
        (exec "SUPER + V" ''ghostty --class="tanjiro.clipse" -e 'clipse' '')
        (hy3Bind "SUPER + T" ''hl.plugin.hy3.change_group("toggletab")'')
        (bind "CTRL + ALT + SHIFT + S" ''hl.dsp.workspace.toggle_special("magic")'')
        (bind "CTRL + ALT + SHIFT + D" ''hl.dsp.window.move({ workspace = "special:magic" })'')
        (bind "SUPER + mouse_down" ''hl.dsp.focus({ workspace = "e+1" })'')
        (bind "SUPER + mouse_up" ''hl.dsp.focus({ workspace = "e-1" })'')
        (bind "code:191" ''hl.dsp.focus({ workspace = "e-1" })'')
        (bind "code:192" ''hl.dsp.focus({ workspace = "e+1" })'')
        (bind "code:193" ''hl.dsp.workspace.toggle_special("magic")'')
        (bind "SUPER + F" "hl.dsp.window.fullscreen()")
        (bind "SUPER + SPACE" ''hl.dsp.window.float({ action = "toggle" })'')
        (bind "SUPER + P" "hl.dsp.window.pin()")
        (exec "Print" "hyprshot -m region --raw | satty --filename - --copy-command wl-copy --early-exit")
        (exec "SHIFT + Print" "hyprshot -m window --raw | satty --filename - --copy-command wl-copy --early-exit")
        (exec "CTRL + Print" "hyprshot -m output --raw | satty --filename - --copy-command wl-copy --early-exit")
        (exec "SUPER + C" "hyprpicker -a")
        (exec "XF86AudioLowerVolume" "${pkgs.wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-")
        (exec "XF86AudioRaiseVolume" "${pkgs.wireplumber}/bin/wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+")
        (exec "XF86AudioMute" "${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
        (exec "XF86AudioPrev" "${pkgs.playerctl}/bin/playerctl previous")
        (exec "XF86AudioNext" "${pkgs.playerctl}/bin/playerctl next")
        (exec "XF86AudioPlay" "${pkgs.playerctl}/bin/playerctl play-pause")
        (bind "SUPER + ALT + R" ''hl.dsp.submap("resize")'')
        # Preserve the original left-resize / right-move mouse bindings.
        {
          _args = [
            "SUPER + mouse:272"
            (lua "hl.dsp.window.resize()")
            { mouse = true; }
          ];
        }
        {
          _args = [
            "SUPER + mouse:273"
            (lua "hl.dsp.window.drag()")
            { mouse = true; }
          ];
        }
      ]
      ++ lib.concatMap (
        i:
        let
          key = if i == 10 then "0" else toString i;
          workspace = toString i;
        in
        [
          (bind "SUPER + ${key}" "hl.dsp.focus({ workspace = ${workspace} })")
          (hy3Bind "SUPER + SHIFT + ${key}" ''hl.plugin.hy3.move_to_workspace("${workspace}")'')
        ]
      ) (lib.range 1 10)
      ++
        lib.concatMap
          (direction: [
            (hy3Bind "SUPER + ${direction.key}" ''hl.plugin.hy3.move_focus("${direction.value}")'')
            (hy3Bind "SUPER + SHIFT + ${direction.key}" ''hl.plugin.hy3.move_window("${direction.value}")'')
          ])
          [
            {
              key = "h";
              value = "left";
            }
            {
              key = "j";
              value = "down";
            }
            {
              key = "k";
              value = "up";
            }
            {
              key = "l";
              value = "right";
            }
          ];
      curve =
        map
          (c: {
            _args = [
              c.name
              {
                type = "bezier";
                points = c.points;
              }
            ];
          })
          [
            {
              name = "easeOutQuint";
              points = [
                [
                  0.23
                  1
                ]
                [
                  0.32
                  1
                ]
              ];
            }
            {
              name = "snappy";
              points = [
                [
                  0.2
                  1
                ]
                [
                  0.2
                  1
                ]
              ];
            }
            {
              name = "overshot";
              points = [
                [
                  0.05
                  0.9
                ]
                [
                  0.1
                  1.05
                ]
              ];
            }
          ];
      animation = [
        {
          leaf = "windows";
          enabled = true;
          speed = 4;
          bezier = "overshot";
          style = "popin 60%";
        }
        {
          leaf = "windowsOut";
          enabled = true;
          speed = 4;
          bezier = "snappy";
          style = "popin 60%";
        }
        {
          leaf = "border";
          enabled = true;
          speed = 8;
          bezier = "default";
        }
        {
          leaf = "borderangle";
          enabled = true;
          speed = 6;
          bezier = "easeOutQuint";
        }
        {
          leaf = "fade";
          enabled = true;
          speed = 4;
          bezier = "snappy";
        }
        {
          leaf = "workspaces";
          enabled = true;
          speed = 5;
          bezier = "easeOutQuint";
          style = "slide";
        }
        {
          leaf = "specialWorkspace";
          enabled = true;
          speed = 5;
          bezier = "easeOutQuint";
          style = "slidevert";
        }
        {
          leaf = "layers";
          enabled = true;
          speed = 4;
          bezier = "snappy";
          style = "fade";
        }
      ];
      layer_rule = {
        name = "launcher";
        match.namespace = "launcher";
        blur = true;
        ignore_alpha = 0.1;
        dim_around = true;
      };
      window_rule = [
        {
          name = "clipse";
          match.class = "tanjiro.clipse";
          float = true;
          size = "622 652";
        }
        {
          name = "dialogs";
          match.title = "^(Open File|Save File|Save As|Choose Files)(.*)$";
          float = true;
          center = true;
        }
        {
          name = "picture-in-picture";
          match.title = "^(Picture-in-Picture)$";
          float = true;
          pin = true;
          keep_aspect_ratio = true;
        }
        {
          name = "fullscreen-idle";
          match.class = ".*";
          idle_inhibit = "fullscreen";
        }
        {
          name = "moonlight";
          match.class = "^(com\\.moonlight_stream\\.Moonlight)$";
          immediate = true;
          opaque = true;
          fullscreen = true;
        }
      ];
    };
    # SUPER+ALT+R enters resize mode; ESC or RETURN leaves it.
    submaps.resize.settings.bind =
      map
        (d: {
          _args = [
            d.key
            (lua "hl.dsp.window.resize({ x = ${toString d.x}, y = ${toString d.y}, relative = true })")
            { repeating = true; }
          ];
        })
        [
          {
            key = "h";
            x = -40;
            y = 0;
          }
          {
            key = "l";
            x = 40;
            y = 0;
          }
          {
            key = "k";
            x = 0;
            y = -40;
          }
          {
            key = "j";
            x = 0;
            y = 40;
          }
        ]
      ++ [
        (bind "escape" ''hl.dsp.submap("reset")'')
        (bind "return" ''hl.dsp.submap("reset")'')
      ];
  };
}
