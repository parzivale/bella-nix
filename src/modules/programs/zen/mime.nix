{
  # What opens files that are not web pages: the browser, for images, video and PDFs. Its
  # codecs limit video to formats like mp4 and webm.
  flake.modules.homeManager.zen =
    { pkgs, ... }:
    let
      # zen-twilight's own entry declares only HTML, XML and http(s), but `mimeapps.list`
      # takes precedence over what a desktop file declares.
      browser = "zen-twilight.desktop";

      types = [
        # what the renderer actually handles natively
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/avif"
        "image/svg+xml"
        "image/bmp"
        "image/x-icon"

        "video/mp4"
        "video/webm"
        "video/ogg"

        "audio/mpeg"
        "audio/ogg"
        "audio/wav"
        "audio/flac"

        # pdf.js, which is a better reader than most of the dedicated ones
        "application/pdf"

        # the ones it already claims, listed so the file is complete
        "text/html"
        "text/xml"
        "application/xhtml+xml"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ];
    in
    {
      # `xdg-open`, which reads the associations below
      home.packages = [ pkgs.xdg-utils ];

      xdg.mimeApps = {
        enable = true;

        # home-manager writes ~/.config/mimeapps.list into the store, so it is read-only: an
        # application's "set as default" fails with a permissions error.
        defaultApplications = builtins.listToAttrs (
          map (t: {
            name = t;
            value = browser;
          }) types
        );
      };
    };
}
