{ config, lib, ... }:
let
  fleet = config.services.hanix.fleet;
in
{
  services.hanix.fleet.role = "slave";
  services.hanix.fleet.groups = [ "slaves" ];
  environment.etc."hanix/role".text = "slave";
  services.caddy = {
    enable = true;
    virtualHosts."*.${fleet.domain}".extraConfig = ''
      tls internal
      respond "HaNix application route unavailable" 503
    '';
  };
  networking.firewall.allowedTCPPorts = [ 80 443 ];
  services.keepalived = lib.mkIf (fleet.vip != null && fleet.vipPeers != [ ]) {
    enable = true;
    extraConfig = ''
      vrrp_instance HANIX {
        state BACKUP
        interface ${fleet.interface}
        virtual_router_id 20
        priority ${toString fleet.vipPriority}
        advert_int 1
        unicast_src_ip ${fleet.address}
        unicast_peer {
          ${lib.concatStringsSep "\n          " fleet.vipPeers}
        }
        virtual_ipaddress { ${fleet.vip}/24 }
      }
    '';
  };
  assertions = [
    {
      assertion = fleet.vip == null || fleet.vipPeers != [ ];
      message = "configured HaNix VIP requires explicit Keepalived peers";
    }
  ];
}
