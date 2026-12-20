{
  description = "Canonical HaNix fleet template";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    hanix.url = "github:SWFL-Electronics/hanix/e09d8f6";
    registry.url = "github:SWFL-Electronics/hanix-registry/d007606";
    registry.inputs.nixpkgs.follows = "nixpkgs";
    registry.inputs.hanix.follows = "hanix";
    sops-nix.url = "github:Mic92/sops-nix/932e54d6ce2b7ed635f4d634562b69904553e78f";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, hanix, registry, sops-nix, ... }:
    let
      system = "x86_64-linux";
      nodeEntries = builtins.readDir ./nodes;
      nodeDirectories = builtins.filter (name: nodeEntries.${name} == "directory")
        (builtins.attrNames nodeEntries);
      nodeNames = builtins.filter
        (name: builtins.pathExists (./nodes + "/${name}/configuration.nix"))
        nodeDirectories;
      groupEntries = builtins.readDir ./groups;
      groupDirectories = builtins.filter (name: groupEntries.${name} == "directory")
        (builtins.attrNames groupEntries);
      groupNames = builtins.filter
        (name: builtins.pathExists (./groups + "/${name}/configuration.nix"))
        groupDirectories;
      validName = name: builtins.match "[a-z][a-z0-9-]*[a-z0-9]$|[a-z]" name != null;
      nodeConfiguration = name: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit hanix; };
        modules = [
          hanix.nixosModules.default
          registry.nixosModules.default
          sops-nix.nixosModules.sops
          (./nodes + "/${name}/configuration.nix")
          ({ config, ... }: {
            assertions = [
              {
                assertion = config.services.hanix.fleet.role != null;
                message = "node ${name} must import exactly one master or slave role group";
              }
              {
                assertion = config.services.hanix.fleet.address != null;
                message = "node ${name} must declare its host address";
              }
              {
                assertion = builtins.elem "common" config.services.hanix.fleet.groups;
                message = "node ${name} must import groups/common";
              }
              {
                assertion = builtins.elem
                  (if config.services.hanix.fleet.role == "master" then "masters" else "slaves")
                  config.services.hanix.fleet.groups;
                message = "node ${name} role group does not match its role";
              }
              {
                assertion = builtins.all (group: builtins.elem group groupNames)
                  config.services.hanix.fleet.groups;
                message = "node ${name} declares an unknown group name";
              }
              {
                assertion = builtins.length config.services.hanix.fleet.groups
                  == builtins.length (nixpkgs.lib.unique config.services.hanix.fleet.groups);
                message = "node ${name} imports a group more than once";
              }
            ];
          })
        ];
      };
      configurations = builtins.listToAttrs (map (name: {
        inherit name;
        value = nodeConfiguration name;
      }) nodeNames);
      pinnedSlave = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          hanix.nixosModules.default
          registry.nixosModules.default
          sops-nix.nixosModules.sops
          ./nodes/sample-slave/configuration.nix
          { services.hanix.hanixapp.hanix-portal.placement.nodes = [ "sample-slave" ]; }
        ];
      };
      invalidNodes = builtins.filter
        (name: !(builtins.pathExists (./nodes + "/${name}/configuration.nix")))
        nodeDirectories;
      invalidGroups = builtins.filter
        (name: !(builtins.pathExists (./groups + "/${name}/configuration.nix")))
        groupDirectories;
    in
    assert nodeNames != [ ];
    assert invalidNodes == [ ];
    assert invalidGroups == [ ];
    assert builtins.all validName nodeNames;
    assert builtins.all validName groupNames;
    {
      nixosConfigurations = configurations;
      templates.default = {
        description = "Canonical HaNix fleet with explicit group-based nodes";
        path = ./.;
      };
      packages.${system}.hanix = hanix.packages.${system}.default;
      checks.${system} = {
        templateLayout = nixpkgs.legacyPackages.${system}.runCommand "hanix-fleet-template-layout" { } ''
          test -f ${./groups/common/configuration.nix}
          test -f ${./groups/masters/configuration.nix}
          test -f ${./groups/slaves/configuration.nix}
          test -f ${./groups/workload/configuration.nix}
          test -f ${./templates/node/configuration.nix}
          test ! -e ${./.}/configuration.nix
          touch $out
        '';
        groupComposition = nixpkgs.legacyPackages.${system}.runCommand "hanix-fleet-group-composition" { } ''
          test "${configurations.sample-master.config.services.hanix.fleet.role}" = master
          test "${configurations.sample-slave.config.services.hanix.fleet.role}" = slave
          test "${if builtins.elem "workload" configurations.sample-slave.config.services.hanix.fleet.groups then "yes" else "no"}" = yes
          test "${if configurations.sample-slave.config.services.hanix.hanixapp.hanix-portal.enabled then "yes" else "no"}" = yes
          test "${builtins.head pinnedSlave.config.services.hanix.hanixapp.hanix-portal.placement.nodes}" = sample-slave
          touch $out
        '';
      };
    };
}
