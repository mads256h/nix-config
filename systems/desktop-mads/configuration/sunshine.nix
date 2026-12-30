{ pkgs, ... }:
{
  services.sunshine = {
    enable = true;
    #capSysAdmin = true;
    openFirewall = true;

    package = pkgs.sunshine.override {
      cudaSupport = true;
      cudaPackages = pkgs.cudaPackages;
    };
  };

  users.users."mads".extraGroups = [ "uinput" ];
}
