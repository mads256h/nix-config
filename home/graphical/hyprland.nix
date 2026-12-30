{
  pkgs,
  lib,
  inputs,
  sysconfig,
  ...
}:
let
  hyprPkgs = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system};
  hyprctl = "${hyprPkgs.hyprland}/bin/hyprctl";
  playerctl = "${pkgs.playerctl}/bin/playerctl -p spotify";
  jq = "${pkgs.jq}/bin/jq";
  grim = "${pkgs.grim}/bin/grim";
  # Saves the screenshot from stdin and copies it to the clipboard
  saveScreenshot = "${pkgs.coreutils}/bin/tee ~/Pictures/screenshots/$(date +%s).png | ${pkgs.wl-clipboard}/bin/wl-copy";

  lua = lib.generators.mkLuaInline;
  exec = command: "hl.dsp.exec_cmd(${builtins.toJSON command})";
  bind = key: action: {
    _args = [
      key
      (lua action)
    ];
  };
  # Same as bind, but with the mod key held down
  modBind = keys: bind (lua ''mod .. " + ${keys}"'');

  # Uses key codes, as the number row gives other symbols when shift is held
  bindWorkspaces =
    modifiers: action:
    map (n: modBind "${modifiers}code:${toString (n + 9)}" (action (toString n))) (lib.range 1 10);

  gameRule = class: {
    match.class = class;
    content = "game";
    immediate = true;
  };
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    package = hyprPkgs.hyprland;
    portalPackage = hyprPkgs.xdg-desktop-portal-hyprland;

    systemd.enableXdgAutostart = true;

    plugins = [
      inputs.hy3.packages.x86_64-linux.hy3
    ];

    settings = {
      mod = {
        _var = "SUPER";
      };

      config = {
        ecosystem.no_update_news = true;
        general = {
          border_size = 0;
          gaps_in = 15;
          gaps_out = 15;
          layout = "hy3";
          allow_tearing = true;
        };
        render = {
          direct_scanout = 2;
        };
        decoration = {
          blur = {
            enabled = true;
            size = 4;
            passes = 2;
            xray = true;
          };
          shadow.enabled = false;
        };
        animations.enabled = false;
        input = {
          kb_layout = "dk";
          numlock_by_default = true;
        };
        misc = {
          disable_hyprland_logo = true;
          disable_splash_rendering = true;

          # Mouse is fucked
          middle_click_paste = false;
        };
        debug = {
          enable_stdout_logs = true;
          disable_logs = false;
        };
      };

      monitor = {
        output = "";
        mode = "preferred";
        position = "auto";
        scale = "1";
      };

      bind = [
        (modBind "SHIFT + Q" "hl.plugin.hy3.kill_active()")
        (modBind "SHIFT + E" "hl.dsp.exit()")

        (modBind "RETURN" (exec "alacritty -e tmux"))
        (modBind "SHIFT + RETURN" (exec "alacritty"))
        (modBind "G" (exec "alacritty -e tmux new-session vifmrun"))
        (modBind "W" (exec "librewolf"))
        (modBind "S" (exec "spotify"))
        (modBind "D" (exec "rofi -show drun"))

        # Screenshot of a selection, the active window and the active monitor
        (modBind "T" (exec "${pkgs.slurp}/bin/slurp | ${grim} -g - - | ${saveScreenshot}"))
        (modBind "SHIFT + T" (
          exec ''${hyprctl} -j activewindow | ${jq} -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' | ${grim} -g - - | ${saveScreenshot}''
        ))
        (modBind "CTRL + T" (
          exec ''${grim} -o "$(${hyprctl} -j activeworkspace | ${jq} -r .monitor)" - | ${saveScreenshot}''
        ))

        (modBind "L" (exec "hyprlock"))

        (bind "XF86AudioRaiseVolume" (exec "wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 10%+"))
        (bind "XF86AudioLowerVolume" (exec "wpctl set-volume @DEFAULT_AUDIO_SINK@ 10%-"))
        (bind "XF86AudioMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
        (bind "XF86AudioMicMute" (exec "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
        (bind "XF86MonBrightnessUp" (exec "${pkgs.brightnessctl}/bin/brightnessctl -q set +10%"))
        (bind "XF86MonBrightnessDown" (exec "${pkgs.brightnessctl}/bin/brightnessctl -q set 10%-"))

        (bind "XF86AudioPrev" (exec "${playerctl} previous"))
        (bind "XF86AudioNext" (exec "${playerctl} next"))
        (bind "XF86AudioPlay" (exec "${playerctl} play-pause"))
        (modBind "ALT + LEFT" (exec "${playerctl} previous"))
        (modBind "ALT + RIGHT" (exec "${playerctl} next"))
        (modBind "ALT + UP" (exec "${playerctl} play-pause"))
        (modBind "ALT + DOWN" (exec "${playerctl} play-pause"))

        (modBind "SHIFT + SPACE" ''hl.dsp.window.float({ action = "toggle" })'')
        (modBind "F" ''hl.dsp.window.fullscreen({ mode = "fullscreen" })'')

        (modBind "LEFT" ''hl.plugin.hy3.move_focus("l")'')
        (modBind "RIGHT" ''hl.plugin.hy3.move_focus("r")'')
        (modBind "UP" ''hl.plugin.hy3.move_focus("u")'')
        (modBind "DOWN" ''hl.plugin.hy3.move_focus("d")'')
        (modBind "H" ''hl.plugin.hy3.make_group("h", { ephemeral = true })'')
        (modBind "V" ''hl.plugin.hy3.make_group("v", { ephemeral = true })'')
      ]
      ++ bindWorkspaces "" (n: ''hl.dsp.focus({ workspace = "${n}" })'')
      ++ bindWorkspaces "SHIFT + " (n: ''hl.plugin.hy3.move_to_workspace("${n}")'')
      ++ [
        (modBind "CTRL + LEFT" ''hl.dsp.workspace.move({ monitor = "-1"})'')
        (modBind "CTRL + RIGHT" ''hl.dsp.workspace.move({ monitor = "+1"})'')
        (modBind "R" ''hl.dsp.submap("resize")'')
        {
          _args = [
            (lua ''mod .. " + mouse:272"'')
            (lua "hl.dsp.window.drag()")
            { mouse = true; }
          ];
        }
      ];

      define_submap = {
        _args = [
          "resize"
          (lua ''
            function()
              hl.bind("right", hl.dsp.window.resize({ x = 10, y = 0, relative = true }), { repeating = true })
              hl.bind("left", hl.dsp.window.resize({ x = -10, y = 0, relative = true }), { repeating = true })
              hl.bind("up", hl.dsp.window.resize({ x = 0, y = -10, relative = true }), { repeating = true })
              hl.bind("down", hl.dsp.window.resize({ x = 0, y = 10, relative = true }), { repeating = true })
              hl.bind("escape", hl.dsp.submap("reset"))
            end
          '')
        ];
      };

      workspace_rule = [
        {
          workspace = "w[tv1]";
          gaps_out = 0;
          gaps_in = 0;
        }
        {
          workspace = "f[1]";
          gaps_out = 0;
          gaps_in = 0;
        }
      ];

      window_rule = [
        (gameRule "gamescope")
        (gameRule "cs2")
        (gameRule "^(steam_app_.*)$")
        (gameRule "hl2_linux")
        {
          match.class = "negative:^Alacritty$";
          no_blur = true;
        }
        {
          match.class = "spotify";
          workspace = "2";
        }
        {
          match.class = "org.keepassxc.KeePassXC";
          workspace = "10";
        }
        {
          match.class = "^(ueberzugpp_.*)$";
          float = true;
          no_initial_focus = true;
          suppress_event = "fullscreen maximize activate activatefocus";
          content = "photo";
          move = "9999 9999";
          no_focus = true;
        }
      ];
    };

    extraConfig = ''
      ok_file = io.open("hypr_loaded_ok", "w")
      ok_file:write("OK")
      ok_file:close()
    '';
  };

  stylix.cursor = {
    name = "BreezeX-RosePine-Linux";
    size = 24;
    package = pkgs.buildEnv {
      name = "rose-pine-cursor-merged";
      paths = with pkgs; [
        rose-pine-hyprcursor
        rose-pine-cursor
      ];
    };
  };
  home.sessionVariables.HYPRCURSOR_THEME = lib.mkForce "rose-pine-hyprcursor";
  home.pointerCursor.hyprcursor.enable = true;

  stylix.icons = {
    enable = true;
    light = "rose-pine";
    dark = "rose-pine";
    package = pkgs.rose-pine-icon-theme;
  };

  programs.waybar = {
    enable = true;
    systemd.enable = true;
    style = ''
      .modules-left #workspaces {
        padding: 0;
      }

      .modules-left #workspaces button {
        border-bottom-style: none;
        padding: 0;
      }

      .modules-left #workspaces button.active,
      .modules-left #workspaces button.focused {
        border-bottom-style: none;
        box-shadow: none;
      }

      #workspaces button.active {
        background: rgba(171, 178, 191, 0.1);
      }
    '';
    settings = {
      mainBar = {
        # bottom, so floating and unmanaged windows (e.g. Steam toasts, which Steam
        # slides to the very bottom of the screen) are drawn over the bar instead
        # of behind it. Tiled windows still keep clear of its reserved space
        layer = "bottom";
        position = "bottom";
        spacing = 4;
        modules-left = [
          "hyprland/workspaces"
          "hyprland/submap"
        ];
        modules-right = [
          "mpris"
          "idle_inhibitor"
          "pulseaudio"
          "network"
          "cpu"
          "memory"
          "disk"
          "temperature"
          "backlight"
          "sway/language"
          "battery"
          "clock"
          "tray"
          "custom/power"
        ];

        mpris = {
          player = "spotify";
          format = "{artist} - {title}";
          format-paused = "<span color=\"#545862\">{artist} - {title}</span>";
          tooltip = false;
          on-click = "${playerctl} previous";
          on-click-middle = "${playerctl} play-pause";
          on-click-right = "${playerctl} next";
        };

        idle_inhibitor = {
          format = "{icon}";
          format-icons = {
            activated = " ";
            deactivated = " ";
          };
        };
        tray = {
          spacing = 10;
        };
        clock = {
          interval = 1;
          format = "{:%Y-%m-%d %H:%M:%S}";
          tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
        };
        cpu = {
          format = "{usage}% ";
          tooltip = false;
        };
        memory = {
          format = "{}% ";
        };
        disk = {
          format = "{percentage_used}% 󰋊";
        };
        temperature = {
          critical-threshold = 80;
          format = "{temperatureC}°C {icon}";
          format-icons = [
            ""
            ""
            ""
          ];
        };
        backlight = {
          format = "{percent}% {icon}";
          format-icons = [
            ""
            ""
            ""
            ""
            ""
            ""
            ""
            ""
            ""
          ];
        };
        battery = {
          states = {
            warning = 30;
            critical = 15;
          };
          format = "{capacity}% {icon}";
          format-full = "{capacity}% {icon}";
          format-charging = "{capacity}% ";
          format-plugged = "{capacity}% ";
          format-alt = "{time} {icon}";
          format-icons = [
            ""
            ""
            ""
            ""
            ""
          ];
        };
        network = {
          format-wifi = "{essid} ({signalStrength}%) ";
          format-ethernet = "{ipaddr} ";
          tooltip-format = "{ifname} via {gwaddr} ";
          format-linked = "{ifname} (No IP) ";
          format-disconnected = "Disconnected ⚠";
          format-alt = "{ifname}: {ipaddr}/{cidr}";
        };
        pulseaudio = {
          scroll-step = 5;
          format = "{volume}% {icon} {format_source}";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = "{volume}% ";
          format-source-muted = "";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "${pkgs.pavucontrol}/bin/pavucontrol";
        };
        "custom/power" = {
          format = "⏻ ";
          tooltip = false;
          menu = "on-click";
          menu-file = "${pkgs.waybar.src}/resources/custom_modules/power_menu.xml";
          menu-actions = {
            shutdown = "systemctl shutdown";
            reboot = "systemctl reboot";
            suspend = "systemctl suspend";
            hibernate = "systemctl hibernate";
          };
        };
      };
    };
  };

  services.hyprpolkitagent.enable = true;
  programs.hyprlock.enable = true;
  services.hyprpaper.enable = true;
  services.hyprpaper.settings = {
    ipc = "on";
    splash = false;
  };

  systemd.user.services.hyprpaper.Service.ExecStartPost =
    "${pkgs.writeShellScript "random-wallpaper" ''
      #!${pkgs.bash}/bin/bash

      ${pkgs.coreutils}/bin/sleep 5s

      WALLPAPER_DIR="$HOME/Pictures/wallpapers/"
      WALLPAPER=$(${pkgs.findutils}/bin/find "$WALLPAPER_DIR" -type f | ${pkgs.coreutils}/bin/shuf -n 1)

      ${hyprctl} hyprpaper wallpaper ,"$WALLPAPER"
    ''}";

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on";
      };

      listener = [
        {
          timeout = 330;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ]
      ++ lib.optionals sysconfig.laptop [
        {
          timeout = 300;
          on-timeout = "loginctl lock-session";
        }
      ];
    };
  };

  services.dunst = {
    enable = true;

    settings = {
      global = {
        width = 300;
        height = "(0, 300)";
        origin = "bottom-right";
        offset = "(30, 50)";
        separator_height = 2;
        padding = 8;
        text_icon_padding = 0;
        frame_width = 1;
      };
      urgency_critical = {
        timeout = 0;
      };
    };
  };

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
    ];
  };

  home.sessionVariables.NIXOS_OZONE_WL = 1;
}
