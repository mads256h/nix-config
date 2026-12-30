{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    wireguard-tools
    smartmontools
  ];
}
