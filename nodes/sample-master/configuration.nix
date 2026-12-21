{ ... }:
{
  imports = [ ../../groups/common/configuration.nix ../../groups/masters/configuration.nix ];
  networking.hostName = "sample-master";
  services.hanix.fleet.address = "192.0.2.11";
  networking.hostId = "a1b2c3d4";
  services.hanix.etcd = {
    enable = true;
    name = "sample-master";
    initialCluster = "sample-master=http://192.0.2.11:2380,sample-slave=http://192.0.2.12:2380";
    initialState = "new";
    clientUrl = "http://192.0.2.11:2379";
    peerUrl = "http://192.0.2.11:2380";
  };
  fileSystems."/" = { device = "zroot/root"; fsType = "zfs"; };
  fileSystems."/boot" = { device = "/dev/disk/by-label/EFI"; fsType = "vfat"; };
  boot.loader.systemd-boot.enable = true;
}
