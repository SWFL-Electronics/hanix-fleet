{ ... }:
{
  imports = [
    ../../groups/common/configuration.nix
    ../../groups/slaves/configuration.nix
    ../../groups/workload/configuration.nix
  ];
  networking.hostName = "sample-slave";
  networking.useDHCP = true;
  services.hanix.fleet.address = "192.0.2.12";
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  boot.loader.grub.devices = [ "/dev/vda" ];
  virtualisation.vmVariant = {
    fileSystems."/" = { device = "/dev/vda"; fsType = "ext4"; };
    boot.loader.grub.devices = [ "/dev/vda" ];
  };
}
