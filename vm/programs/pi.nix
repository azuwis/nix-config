{
  config,
  pkgs,
  ...
}:

{
  environment.systemPackages = [ pkgs.wrapped-pi ];
  virtualisation.sharedDirectories.pi = {
    source = ''"$HOME"/.pi'';
    target = "${config.vm.home}/.pi";
  };
  vm.ssh.hostPort = 31024;
}
