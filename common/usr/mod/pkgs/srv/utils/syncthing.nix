{
  hostname,
  ...
}:

{
  services.syncthing = {
    enable = true;
    guiAddress = if hostname == "main" then "192.168.1.88:8384" else "127.0.0.1:8384";
  };
}
