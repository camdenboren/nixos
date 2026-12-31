{
  pkgs,
  inputs,
  rice,
  ...
}:

let
  coral = rice == "coral";
  nothin = rice == "nothin";
  shinjuku = rice == "shinjuku";
  baseDomain = "home.local";
  tailnetAddress = "100.99.5.32:8082";
  URLs = {
    home = "https://${baseDomain}";
    pdf = "https://pdf.${baseDomain}/";
    box = "https://box.${baseDomain}/";
    car = "https://car.${baseDomain}/";
    log = "https://log.${baseDomain}/";
    alc = "https://alc.${baseDomain}/";
    chat = "https://chat.${baseDomain}/";
    sync = "https://sync.${baseDomain}/";
    draw = "https://draw.${baseDomain}/";
    ntfy = "https://ntfy.${baseDomain}/";
    util = "https://util.${baseDomain}/";
    omdb = "https://omdb.${baseDomain}/";
    gist = "https://gist.${baseDomain}/";
    read = "https://read.${baseDomain}/";
    todo = "https://todo.${baseDomain}/";
    lift = "https://lift.${baseDomain}/";
    notes = "https://notes.${baseDomain}/";
    media = "https://media.${baseDomain}/";
    image = "https://image.${baseDomain}/";
    money = "https://money.${baseDomain}/";
    vault = "https://vault.${baseDomain}/";
    photos = "https://photos.${baseDomain}/";
    design = "https://design.${baseDomain}/";
    strata = "https://strata.${baseDomain}/";
    archive = "https://archive.${baseDomain}/";
    unsloth = "https://unsloth.${baseDomain}/";
    syncMain = "https://sync-main.${baseDomain}/";
  };
  icons = {
    alc-calc = "${pkgs.alc-calc-web}/app-icon.png";
    strata = "${pkgs.strata-cli}/${pkgs.python3.sitePackages}/serve/web/favicon.svg";
    chisel = "${inputs.chisel}/front/public/logo.svg";
    centhia = "${inputs.chatbot-util}/front/src/assets/logo.png";
    readest = "${inputs.readest-src}/data/icons/readest-book.png";
    omdb-lookup = "${pkgs.fetchurl {
      url = "https://www.omdb.org/images/layout/omdb-logo.png";
      hash = "sha256-k1+qdwNZ1C2Oji5r49pvOuw6YcGZnWT/gKMaFGstE9k=";
    }}";
  };
  backgrounds = {
    coral = ../../../../../../common/usr/rice/wallpapers/coral.jpg;
    nothin = ../../../../../../common/usr/rice/wallpapers/nothin.jpg;
    skyline = ../../../../../../common/usr/rice/wallpapers/skyline.jpg;
    shinjuku = ../../../../../../common/usr/rice/wallpapers/shinjuku.jpg;
  };
  homepageIconsURI = "$out/share/homepage/public/icons";
  homepageImagesURI = "$out/share/homepage/public/images";
  package = pkgs.homepage-dashboard.overrideAttrs (oldAttrs: {
    postInstall = oldAttrs.postInstall or "" + ''
      mkdir -p ${homepageIconsURI}
      mkdir -p ${homepageImagesURI}
      ln -s ${icons.alc-calc} ${homepageIconsURI}/alc-calc.png
      ln -s ${icons.chisel} ${homepageIconsURI}/chisel.svg
      ln -s ${icons.centhia} ${homepageIconsURI}/centhia.png
      ln -s ${icons.readest} ${homepageIconsURI}/readest.png
      ln -s ${icons.strata} ${homepageIconsURI}/strata.svg
      ln -s ${icons.omdb-lookup} ${homepageIconsURI}/omdb-lookup.png
      ln -s ${backgrounds.coral} ${homepageImagesURI}/coral.jpg
      ln -s ${backgrounds.nothin} ${homepageImagesURI}/nothin.jpg
      ln -s ${backgrounds.shinjuku} ${homepageImagesURI}/shinjuku.jpg
      ln -s ${backgrounds.skyline} ${homepageImagesURI}/skyline.jpg
    '';
  });
in
{
  services.homepage-dashboard = {
    enable = true;
    inherit package;
    openFirewall = true;
    allowedHosts = "${baseDomain},${tailnetAddress}";

    settings = {
      background = {
        image = "/images/${rice}.jpg";
        blur = "md";
      };
      theme = "dark";
      color =
        if coral then
          "teal"
        else if nothin then
          "purple"
        else if shinjuku then
          "slate"
        else
          "red";
      base = URLs.home;
      statusStyle = "dot";
      layout = {
        AI = {
          style = "row";
          columns = 2;
        };
        Content = {
          style = "row";
          columns = 2;
        };
        Graphics = {
          style = "row";
          columns = 2;
        };
        Tracking = {
          style = "row";
          columns = 2;
        };
        Utilities = {
          style = "row";
          columns = 2;
        };
      };
    };

    widgets = [
      {
        resources = {
          cpu = true;
          disk = [
            "/"
            "/mnt/media"
          ];
          memory = true;
        };
      }
      {
        datetime = {
          format = {
            timeStyle = "short";
            timeZone = "America/Chicago";
          };
        };
      }
    ];

    services = [
      {
        AI = [
          {
            Chat = {
              icon = "open-webui";
              href = URLs.chat;
              siteMonitor = URLs.chat;
            };
          }
          {
            Image = {
              icon = "invoke-ai";
              href = URLs.image;
              siteMonitor = URLs.image;
            };
          }
          {
            Unsloth = {
              icon = "sh-unsloth";
              href = URLs.unsloth;
              siteMonitor = URLs.unsloth;
            };
          }
          {
            Strata = {
              icon = "/icons/strata.svg";
              href = URLs.strata;
              siteMonitor = URLs.strata;
            };
          }
          {
            Util = {
              icon = "/icons/centhia.png";
              href = URLs.util;
              siteMonitor = URLs.util;
            };
          }
        ];
      }
      {
        Content = [
          {
            Archive = {
              icon = "kiwix-light";
              href = URLs.archive;
              siteMonitor = URLs.archive;
            };
          }
          {
            Media = {
              icon = "jellyfin";
              href = URLs.media;
              siteMonitor = URLs.media;
            };
          }
          {
            Read = {
              icon = "/icons/readest.png";
              href = URLs.read;
              siteMonitor = URLs.read;
            };
          }
          {
            OMDb = {
              icon = "/icons/omdb-lookup.png";
              href = URLs.omdb;
              siteMonitor = URLs.omdb;
            };
          }
          {
            Photos = {
              icon = "immich";
              href = URLs.photos;
              siteMonitor = URLs.photos;
            };
          }
        ];
      }
      {
        Graphics = [
          {
            Design = {
              icon = "penpot-light";
              href = URLs.design;
              siteMonitor = URLs.design;
            };
          }
          {
            Draw = {
              icon = "draw-io";
              href = URLs.draw;
              siteMonitor = URLs.draw;
            };
          }
        ];
      }
      {
        Tracking = [
          {
            Box = {
              icon = "homebox";
              href = URLs.box;
              siteMonitor = URLs.box;
            };
          }
          {
            Car = {
              icon = "lubelogger";
              href = URLs.car;
              siteMonitor = URLs.car;
            };
          }
          {
            Money = {
              icon = "actual-budget";
              href = URLs.money;
              siteMonitor = URLs.money;
            };
          }
          {
            Lift = {
              icon = "/icons/chisel.svg";
              href = URLs.lift;
              siteMonitor = URLs.lift;
            };
          }
        ];
      }
      {
        Utilities = [
          {
            alc-calc = {
              icon = "/icons/alc-calc.png";
              href = URLs.alc;
              siteMonitor = URLs.alc;
            };
          }
          {
            Gist = {
              icon = "opengist";
              href = URLs.gist;
              siteMonitor = URLs.gist;
            };
          }
          {
            Log = {
              icon = "open-observe";
              href = URLs.log;
              siteMonitor = URLs.log;
            };
          }
          {
            Notes = {
              icon = "outline";
              href = URLs.notes;
              siteMonitor = URLs.notes;
            };
          }
          {
            Ntfy = {
              icon = "ntfy";
              href = URLs.ntfy;
              siteMonitor = URLs.ntfy;
            };
          }
          {
            PDF = {
              icon = "bentopdf";
              href = URLs.pdf;
              siteMonitor = URLs.pdf;
            };
          }
          {
            Sync = {
              icon = "syncthing";
              href = URLs.sync;
              siteMonitor = URLs.sync;
            };
          }
          {
            "Sync (main)" = {
              icon = "syncthing";
              href = URLs.syncMain;
              siteMonitor = URLs.syncMain;
            };
          }
          {
            Todo = {
              icon = "sh-will-be-done";
              href = URLs.todo;
              siteMonitor = URLs.todo;
            };
          }
          {
            Vault = {
              icon = "vaultwarden-light";
              href = URLs.vault;
              siteMonitor = URLs.vault;
            };
          }
        ];
      }
    ];
  };
}
