{
  config,
  pkgs,
  sysconfig,
  lib,
  ...
}:
{
  stylix = {
    enable = true;
    base16Scheme = "${pkgs.base16-schemes}/share/themes/onedark.yaml";
    polarity = "dark";
    fonts.sizes.applications = 10;
    fonts.sizes.terminal = 11;
    fonts.serif = lib.mkIf sysconfig.graphical {
      package = pkgs.noto-fonts;
      name = "Noto Sans";
    };
    fonts.sansSerif = lib.mkIf sysconfig.graphical {
      package = pkgs.noto-fonts;
      name = "Noto Sans";
    };
    fonts.monospace = lib.mkIf sysconfig.graphical {
      package = pkgs.nerd-fonts.hack;
      name = "Hack Nerd Font";
    };
    fonts.emoji = lib.mkIf sysconfig.graphical {
      package = pkgs.noto-fonts-color-emoji;
      name = "Noto Color Emoji";
    };
    cursor = lib.mkIf sysconfig.graphical {
      package = pkgs.kdePackages.breeze;
      name = "Breeze";
      size = 32;
    };

    autoEnable = sysconfig.graphical; # Only enable specific stuff on non-graphical environments
  };
}
