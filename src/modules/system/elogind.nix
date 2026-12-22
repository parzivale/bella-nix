{
  # finix only: elogind as the session manager. libseat uses it to give the compositor the display
  # and input devices, and greetd's PAM stack uses it to create /run/user/<uid>. A host imports
  # this or `sessiond`.
  flake.modules.finix.elogind = {
    services.elogind.enable = true;
  };
}
