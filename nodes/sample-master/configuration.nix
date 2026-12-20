{ ... }:
{
  imports = [ ../../groups/common/configuration.nix ../../groups/masters/configuration.nix ];
  networking.hostName = "sample-master";
  networking.useDHCP = true;
  services.hanix.fleet.address = "192.0.2.11";
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  boot.loader.grub.devices = [ "/dev/vda" ];
  virtualisation.vmVariant = {
    fileSystems."/" = { device = "/dev/vda"; fsType = "ext4"; };
    boot.loader.grub.devices = [ "/dev/vda" ];
  };
}
