{ ... }:
{
  services.hanix.fleet.role = "master";
  services.hanix.fleet.groups = [ "masters" ];
  environment.etc."hanix/role".text = "master";
}
