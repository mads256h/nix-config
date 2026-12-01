{ ... }:
{
  services.minecraft-server = {
    enable = true;
    eula = true;
    dataDir = "/mnt/data/minecraft-aau";
    openFirewall = true;
    # Decrease the reserved memory from default 2gb to something more reasonable
    jvmOpts = "-Xmx2048M -Xms256M";
  };
}
