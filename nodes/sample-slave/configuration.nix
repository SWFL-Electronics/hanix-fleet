{ ... }:
{
  imports = [
    ../../groups/common/configuration.nix
    ../../groups/slaves/configuration.nix
    ../../groups/workload/configuration.nix
  ];
  networking.hostName = "sample-slave";
  services.hanix.fleet.address = "192.0.2.12";
  networking.hostId = "d4c3b2a1";
  services.hanix.fleet.vip = "192.0.2.20";
  services.hanix.fleet.vipPeers = [ "192.0.2.13" ];
  services.hanix.fleet.vipPriority = 100;
  services.hanix.etcd = {
    enable = true;
    name = "sample-slave";
    initialCluster = "sample-master=http://192.0.2.11:2380,sample-slave=http://192.0.2.12:2380";
    initialState = "new";
    clientUrl = "http://192.0.2.12:2379";
    peerUrl = "http://192.0.2.12:2380";
  };
  fileSystems."/" = { device = "zroot/root"; fsType = "zfs"; };
  fileSystems."/boot" = { device = "/dev/disk/by-label/EFI"; fsType = "vfat"; };
  boot.loader.systemd-boot.enable = true;
}
