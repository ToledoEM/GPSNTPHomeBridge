# NTP & GPS Home Bridge

[![CI](https://github.com/ToledoEM/GPSNTPHomeBridge/actions/workflows/ci.yml/badge.svg)](https://github.com/ToledoEM/GPSNTPHomeBridge/actions/workflows/ci.yml)
[![codecov](https://codecov.io/gh/ToledoEM/GPSNTPHomeBridge/branch/main/graph/badge.svg)](https://codecov.io/gh/ToledoEM/GPSNTPHomeBridge)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Python 3.9+](https://img.shields.io/badge/python-3.9%2B-blue.svg)](https://www.python.org/)
[![Platform: Raspberry Pi](https://img.shields.io/badge/platform-Raspberry%20Pi-c51a4a.svg)](https://www.raspberrypi.com/)
[![Home Assistant](https://img.shields.io/badge/Home%20Assistant-REST%20sensor-41BDF5.svg)](https://www.home-assistant.io/integrations/rest/)

<p align="center">
  <img src="img/NTP&GPSLogo.png" alt="NTP & GPS Logo">
</p>

Reads NTP and GPS status from a Raspberry Pi and serves it as JSON over HTTP, so Home Assistant can pick it up with REST sensors.

Built for the case where you already run a GPS-disciplined NTP server at home and want to see whether it is behaving: stratum, jitter, which peers are answering, how many satellites the receiver can see.

> [!NOTE]
> **New update procedure since 0.4.0.** HACS updates only the Home Assistant integration. Update the bridge on the Pi with one command:
>
> ```bash
> sudo /opt/ntphomebridge/gpsntphomebridge.sh --update
> ```
>
> Coming from 0.3.1 or older, that file does not exist yet. Follow the one-time step in [Update](#update).

## Architecture

![logical_architecture](img/logic_graphviz.png)

## Requirements

A Raspberry Pi running a Debian-based OS, a GPS receiver on a serial or USB port, and root access. The installer pulls in `ntp` (or `chrony`), `gpsd`, `jq`, Python 3 and a web server if you do not already have one.

## Installation

[![Open your Home Assistant instance and open a repository inside the Home Assistant Community Store.](https://my.home-assistant.io/badges/hacs_repository.svg)](https://my.home-assistant.io/redirect/hacs_repository/?owner=ToledoEM&repository=GPSNTPHomeBridge&category=integration)

Run this on the Pi that has the GPS receiver attached, not on your Home Assistant host.

Download the installer and read it before running it. It runs as root and installs packages:

```bash
curl -fsSLO https://raw.githubusercontent.com/ToledoEM/GPSNTPHomeBridge/main/gpsntphomebridge.sh
less gpsntphomebridge.sh
sudo bash gpsntphomebridge.sh
```

If you have already cloned the repository, run it directly:

```bash
sudo ./gpsntphomebridge.sh
```

It installs the dependencies, copies the collection scripts to `/opt/ntphomebridge/`, sets up two systemd services, and starts them. NTP data refreshes every 60 seconds, GPS every 15.

The installer clones the repository itself when it needs the collection scripts, so downloading the single file is enough to start.

### Install modes

Run in a terminal with no mode flag, the installer opens a menu. Move with the arrow keys or the numbers; each entry shows what it will do before you press Enter. Run without a terminal (piped or scripted), it does a full install as before.

| Mode | Flag | What it does |
| ------ | ------ | -------------- |
| Full install | `--full` | Installs and enables the NTP daemon, gpsd and a web server, then the bridge. For a Pi with nothing set up yet |
| Bridge only | `--bridge-only` | Installs only the bridge: the collection scripts in `/opt/ntphomebridge/`, the config in `/etc/ntphomebridge/` and the two systemd services. For a machine where ntpd or chrony, gpsd and a web server already run |
| Update | `--update` | Updates an installed bridge to the newest release and keeps its settings |
| Uninstall | `--uninstall` | Removes the bridge |

The bridge is the part that reads your NTP daemon and gpsd and publishes the readings as JSON. It does not keep time or talk to the GPS receiver itself.

### Bridge only

```bash
sudo ./gpsntphomebridge.sh --bridge-only
```

The installer leaves the NTP daemon, gpsd and the web server as they are. It does not install, enable or restart any of them. It reports on chrony if it finds `chronyc` and on ntpd if it finds `ntpq`; when both are present it picks the one that is running. Pass `--ntp-server` to choose yourself.

If something the bridge needs is missing (`python3`, `jq`, `ntpq` or `chronyc`, `gpsd`, a web server), the installer lists it and asks before installing anything. Say no and it stops, unless only gpsd or the web server is missing, in which case it carries on without them.

The JSON files go to `/var/www/html` unless you pass `--web-root` or an earlier install saved another directory. Your web server has to serve that directory.

### Update

```bash
sudo /opt/ntphomebridge/gpsntphomebridge.sh --update
```

This looks up the newest release on GitHub and, if it is newer than the installed one, copies its scripts to `/opt/ntphomebridge/` and restarts the two services. It asks nothing, keeps the NTP daemon and web root you chose, and installs no packages. If the download fails, the installed bridge stays as it is.

![Updating the bridge with --update](img/update_bridge.png)

Version 0.3.1 and older did not keep a copy of the installer. Update those once with a fresh download:

```bash
curl -fsSLO https://raw.githubusercontent.com/ToledoEM/GPSNTPHomeBridge/main/gpsntphomebridge.sh
sudo bash gpsntphomebridge.sh --update
```

### Uninstall

```bash
sudo ./gpsntphomebridge.sh --uninstall
```

This stops and removes `ntphomebridge.service` and `gpshomebridge.service`, deletes `/opt/ntphomebridge/` and `/etc/ntphomebridge/`, and removes the three JSON files from the web root. It asks for confirmation first.

The installer does not remove packages, because it cannot tell which ones you use for something else. If you no longer need them, remove them yourself:

```bash
sudo apt-get remove gpsd lighttpd jq
sudo apt-get autoremove
```

Add `ntp` or `chrony` to that list only if you do not want the machine to keep time.

### Installer options

| Flag | Default | What it does |
| ------ | --------- | -------------- |
| `--full`, `--bridge-only`, `--update`, `--uninstall` | menu, or `--full` without a terminal | Install mode, see above |
| `--ntp-server ntpd\|chronyd` | the saved one, otherwise `ntpd`; with `--bridge-only`, the one found | Which NTP daemon to report on. `ntp` and `chrony` work too |
| `--web-root DIR` | the saved one, otherwise `/var/www/html` | Where the JSON files are published. Point it at a directory your web server already serves; the installer does not change the web server config |
| `--skip-gpsd` | off | Full install only: leave gpsd alone, for a setup where it is already configured. gpsd is still installed if it is missing |
| `-h`, `--help` | | Print usage |

```bash
sudo ./gpsntphomebridge.sh --ntp-server chronyd
```

The installer saves the choice in `/etc/ntphomebridge/bridge.env` and in the systemd unit, and keeps it when you run it again. To switch, run it again with the flag.

### chrony

With `--ntp-server chronyd` the endpoints keep the same names and fields, so the integration and REST sensors work unchanged. chrony has no equivalent for `status`, `status_flags` or `precision`, so those stay empty.

On Debian and Raspberry Pi OS, `chrony` and `ntp` conflict: installing one removes the other.

### GPS device

The installer enables `gpsd` but leaves the device to you, since it depends on your hardware. Set it in `/etc/default/gpsd`:

```bash
DEVICES="/dev/ttyAMA0"     # or /dev/ttyUSB0, /dev/ttyACM0, ...
GPSD_OPTIONS="-n"
```

Restart with `sudo systemctl restart gpsd`. Check the receiver is talking before you expect anything on the GPS endpoint. `gpspipe` comes from the `gpsd-clients` package, which the installer does not pull in:

```bash
sudo apt install gpsd-clients
gpspipe -w -n 10
```

## Endpoints

| Endpoint | Contents |
| ---------- | ---------- |
| `http://<server_ip>/ntpq_crv.json` | Stratum, frequency, jitter, wander, precision, offset, the decoded status flags and the installed bridge version (`bridge_version`) |
| `http://<server_ip>/ntpq_pn.json` | One entry per peer: address, tally code, stratum, reach, delay, offset, jitter |
| `http://<server_ip>/gps.json` | Satellite counts, per-constellation breakdown, average signal strength, DOP values and the satellite list |

Anyone who can reach the Pi can read these. Keep them on a trusted network, and put a reverse proxy with auth in front if you need more than that.

![ntpq_crv](img/ntpq_crv.png)

![ntpq_pn](img/ntpq_pn.png)

## Home Assistant

Two ways to get the data in. The custom integration sets everything up from the UI and is the easier option. The REST sensor YAML below still works if you would rather configure it by hand.

### Custom integration

In HACS, search for *GPS & NTP Home Bridge*, download it, and restart Home Assistant. Then add it under **Settings, Devices & services, Add integration**, search for *GPS & NTP Home Bridge*, and enter the address of the Pi. Home Assistant can run on any device on the network, as long as it can reach the Pi over HTTP.

It creates a device with sensors for stratum, frequency, system and clock jitter, clock wander, offset, precision, the synced peer and peer reachability, plus satellite counts, satellite ratio, average signal strength, HDOP and the fix timestamp. Peer details and the per-constellation breakdown come as attributes.

An update entity, "Bridge", compares the version on the Pi with the version of the integration, which are released together. When the bridge is older it shows an update with the command to run; Home Assistant cannot install it for you. A bridge on 0.3.1 or older does not report its version and shows as unknown.

The integration polls at the same rate the services refresh: NTP every 60 seconds, GPS every 15.

#### Dashboard cards

The integration ships a dashboard strategy that builds the cards for you. It looks up the bridge's sensors itself, so there are no entity IDs to edit and no resource to register.

For a whole dashboard, create a new dashboard, open the raw configuration editor and replace the contents with:

```yaml
strategy:
  type: custom:gps-ntp
```

To add it as one view of an existing dashboard:

```yaml
views:
  - title: GPS & NTP
    path: gps-ntp
    strategy:
      type: custom:gps-ntp
      cards: [status, gauges, peers, offset_jitter, sky_plot]
      hours: 24
```

| Option | Default | Meaning |
| ---------- | ---------- | ---------- |
| `cards` | all | List of card names from the table below |
| `hours` | `24` | Time span of the history charts |
| `device_id` | first bridge found | Which bridge to show when more than one is set up |

| Name | Card | Needs |
| ---------- | ---------- | ---------- |
| `status` | Status tiles with a trend line: stratum, synced peer, offset, system jitter, satellites used, HDOP | nothing |
| `history` | History graphs: offset and jitter, satellites used and visible | nothing |
| `gauges` | Gauges: satellites used %, signal strength, HDOP | nothing |
| `peers` | Peer table: tally, address, stratum, reach, offset, jitter | nothing |
| `offset_jitter` | Offset line over jitter areas | apexcharts-card |
| `frequency_wander` | Frequency and clock wander | apexcharts-card |
| `constellations` | Satellites per constellation, as a donut | apexcharts-card |
| `satellites` | Satellites used against visible | apexcharts-card |
| `hdop_signal` | HDOP and signal strength | apexcharts-card |
| `sky_plot` | Sky plot: each satellite by azimuth and elevation, sized by signal, filled when used. Hover for elevation, azimuth and signal | plotly-graph-card |
| `offset_histogram` | Offset histogram | plotly-graph-card |
| `peer_scatter` | Peers by delay and offset | plotly-graph-card |
| `offset_zoom` | Offset and jitter, zoomable | plotly-graph-card |
| `satellite_signal` | Signal strength per satellite, used ones in green | plotly-graph-card |
| `sparklines` | Compact sparklines: offset, system jitter, satellites, HDOP | mini-graph-card |

The first four use cards built into Home Assistant. The others need [apexcharts-card](https://github.com/RomRider/apexcharts-card), [plotly-graph-card](https://github.com/dbuezas/lovelace-plotly-graph-card) or [mini-graph-card](https://github.com/kalkih/mini-graph-card), all installable from HACS. Without a `cards` list, the strategy leaves out any card whose library is missing. Name such a card in `cards` and the view shows a note saying which library it needs.

### REST sensors

Add these to `configuration.yaml`, then restart Home Assistant. Replace `YOUR_SERVER_IP` with the address of your Pi.

#### NTP

```yaml
sensor:
  - platform: rest
    name: ntp_server_status
    unique_id: ntp_server_status
    resource: http://YOUR_SERVER_IP/ntpq_crv.json
    value_template: "{{ value_json.stratum }}"
    method: GET
    verify_ssl: false
    timeout: 30
    force_update: true
    scan_interval: 60
    json_attributes:
      - stratum
      - frequency
      - sys_jitter
      - clk_jitter
      - clk_wander
      - precision
      - offset
      - refid
      - status
      - status_flags
```

The sensor state is the stratum. Everything else lands in attributes. `status_flags` holds the decoded words from the `ntpq` status line, such as `leap_none`, `sync_ntp` and `clock_sync`.

#### GPS

```yaml
sensor:
  - platform: rest
    name: gps_server
    unique_id: gps_server
    resource: http://YOUR_SERVER_IP/gps.json
    value_template: "{{ value_json.used_satellites }}"
    method: GET
    verify_ssl: false
    timeout: 30
    force_update: true
    scan_interval: 30
    json_attributes:
      - total_satellites
      - used_satellites
      - satellite_ratio
      - avg_signal_strength
      - gnss_breakdown
      - dop_values
      - timestamp
      - satellites
```

The counts, constellation breakdown and average signal strength arrive precomputed, so read them as attributes instead of recalculating them in a template.

#### Template sensors

Split the attributes into their own entities if you want to graph them:

```yaml
template:
  - sensor:
      - name: "NTP Server Stratum"
        state: "{{ state_attr('sensor.ntp_server_status', 'stratum') }}"
        unique_id: "ntp_server_stratum"
        state_class: measurement
        icon: mdi:server-network

      - name: "NTP Server Frequency"
        state: "{{ state_attr('sensor.ntp_server_status', 'frequency') }}"
        unique_id: "ntp_server_frequency"
        state_class: measurement
        icon: mdi:speedometer

      - name: "NTP Server System Jitter"
        state: "{{ state_attr('sensor.ntp_server_status', 'sys_jitter') }}"
        unique_id: "ntp_server_sys_jitter"
        state_class: measurement
        icon: mdi:chart-line

      - name: "NTP Server Clock Jitter"
        state: "{{ state_attr('sensor.ntp_server_status', 'clk_jitter') }}"
        unique_id: "ntp_server_clk_jitter"
        state_class: measurement
        icon: mdi:clock

      - name: "NTP Server Clock Wander"
        state: "{{ state_attr('sensor.ntp_server_status', 'clk_wander') }}"
        unique_id: "ntp_server_clk_wander"
        state_class: measurement
        icon: mdi:clock-alert

      - name: "NTP Server Precision"
        state: "{{ state_attr('sensor.ntp_server_status', 'precision') }}"
        unique_id: "ntp_server_precision"
        state_class: measurement
        icon: mdi:target

      - name: "used_satellites"
        state: "{{ state_attr('sensor.gps_server', 'used_satellites') }}"
        unique_id: "used_satellites"
        state_class: measurement
        icon: mdi:satellite-variant

      - name: "total_satellites"
        state: "{{ state_attr('sensor.gps_server', 'total_satellites') }}"
        unique_id: "total_satellites"
        state_class: measurement
        icon: mdi:satellite-variant

      - name: "signal_strength"
        state: "{{ state_attr('sensor.gps_server', 'avg_signal_strength') }}"
        unique_id: "signal_strength"
        state_class: measurement
        unit_of_measurement: dBHz
        icon: mdi:signal-variant

      - name: "satellite_ratio"
        state: "{{ state_attr('sensor.gps_server', 'satellite_ratio') | round(1) }}"
        unique_id: "satellite_ratio"
        state_class: measurement
        unit_of_measurement: "%"
        icon: mdi:percent

      - name: "glonass_satellites"
        state: "{{ (state_attr('sensor.gps_server', 'gnss_breakdown') or {}).get('glonass', 0) }}"
        unique_id: "glonass_satellites"
        state_class: measurement
        icon: mdi:satellite-variant

      - name: "gps_hdop"
        state: "{{ (state_attr('sensor.gps_server', 'dop_values') or {}).get('hdop', 0) }}"
        unique_id: "gps_hdop"
        state_class: measurement
        icon: mdi:crosshairs-gps
```

gpsd reports signal strength in dB-Hz, not dBm.

#### Dashboard

```yaml
type: entities
title: NTP & GPS Monitoring
entities:
  - entity: sensor.ntp_server_stratum
  - entity: sensor.ntp_server_clock_jitter
  - entity: sensor.used_satellites
  - entity: sensor.total_satellites
  - entity: sensor.signal_strength
  - entity: sensor.gps_hdop
```

These entity IDs come from the `name:` values above. Rename a sensor and the card needs the same change.

![GPS in Home Assistant](img/gps.png)

## Reading the numbers

### NTP

`stratum` is how far you sit from a reference clock. A working GPS setup should read 1, meaning the Pi is attached to one directly. 2 or more means it fell back to syncing over the network. 16 means it gave up and is not synchronised at all.

`frequency` is the correction applied to the local oscillator in parts per million, usually somewhere between -100 and +100. The absolute number matters less than whether it holds still. Steady drift usually turns out to be temperature.

`sys_jitter` and `clk_jitter` measure short-term instability in seconds, normally microseconds to milliseconds, and lower is better. The first covers the time source as a whole, the second only the local hardware.

![Clock Jitter](img/clock_jitter.png)

`clk_wander` tracks stability over longer periods and usually stays under 0.001. Expect it to creep up as an oscillator ages or the room warms.

![Clock Wander](img/clock_wander.png)

`precision` is clock resolution as a power of two. -20 works out to 2^-20 seconds, near enough a microsecond.

`reach` records whether each of the last eight polls got an answer, served as a decimal number. 255 means all eight landed, 0 means the peer has gone quiet, and anything between means you are dropping responses.

`tally` is the verdict `ntpq` reached about each peer: `*` for the one in use, `+` for a viable candidate, `-` for an outlier it threw out, blank for one it is ignoring.

### GPS

Every satellite reports `PRN` as its identifier, `el` for degrees above the horizon, `az` for degrees from north, `ss` for signal strength in dB-Hz, and `used` for whether it fed into the current fix. A satellite received on more than one band, such as L1 and L5, counts once and shows its strongest signal, preferring signals used in the fix; `signals` then lists each one. `sigid` is gpsd's signal ID and is missing when gpsd reports 0 or does not know the signal. Do not rely on it to tell the bands apart with NMEA receivers: gpsd 3.25 reports none for GPS L5 or Galileo E5a, and 3.26.1 still reports none for Galileo E5a.

`satellite_ratio` is the share of visible satellites that made it into the fix. `gnss_breakdown` splits the count across GPS, GLONASS, Galileo, BeiDou, QZSS, SBAS, IMES and NavIC.

The DOP figures describe how much satellite geometry is hurting accuracy: `hdop` for horizontal position, `vdop` for altitude, `pdop` for the 3D fix, `gdop` for position and time together. Under 1 is excellent, 1 to 2 is good, 2 to 5 is workable, and past 10 there is not much point trusting it.

## License

MIT. See [LICENSE](LICENSE).
