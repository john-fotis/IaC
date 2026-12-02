# Disable CPU Boost

Disables CPU boost at boot using a `systemd` oneshot service to keep thermals, fan noise, or power draw in check.

## Systemd Service

Create `/etc/systemd/system/disable-cpu-boost.service`:

```ini
[Unit]
Description=Disable CPU Boost
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'echo 0 > /sys/devices/system/cpu/cpufreq/boost'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

## Setup

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now disable-cpu-boost.service
```

## Verify

```bash
cat /sys/devices/system/cpu/cpufreq/boost
systemctl is-active disable-cpu-boost.service
```

`/sys/devices/system/cpu/cpufreq/boost` should return 0.

`systemctl is-active disable-cpu-boost.service` should return active
