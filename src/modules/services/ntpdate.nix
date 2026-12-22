_: {
  # Sets the clock once a boot from pool.ntp.org, with busybox `ntpd -q`, and writes it back to
  # the RTC. For harmonix machines whose RTC can lose its time when the battery runs flat. The
  # unit waits for a default route without bound and ntpd retries until it gets an answer, so
  # a machine which boots offline has its clock set when it joins a network.
  #
  # harmonix only: the nixos hosts have systemd-timesyncd by default.
  flake.modules.harmonix.ntpdate =
    { modules, ... }:
    {
      imports = [ modules.ntpdate ];

      services.ntpdate.enable = true;
    };
}
