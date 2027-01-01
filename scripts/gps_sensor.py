#!/usr/bin/env python3

import json
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

# gnssid -> constellation, per the gpsd JSON protocol (gpsd_json, SKY, Table 30)
GNSS_IDS = {
    0: 'gps',
    1: 'sbas',
    2: 'galileo',
    3: 'beidou',
    4: 'imes',
    5: 'qzss',
    6: 'glonass',
    7: 'navic',
}


# svid that gpsd reports for GLONASS satellites it cannot identify
UNKNOWN_SVID = 255


def satellite_key(entry):
    """Identify the satellite an entry belongs to, or None if it is unknown."""
    gnssid, svid = entry.get('gnssid'), entry.get('svid')
    if gnssid is not None and svid and svid != UNKNOWN_SVID:
        return gnssid, svid
    # Older gpsd versions only report the PRN
    return entry.get('PRN') or None


def has_position(entry):
    """Elevation and azimuth are only useful together.

    Before 3.28, gpsd reports 0/0 when an NMEA receiver sends no position.
    """
    el, az = entry.get('el'), entry.get('az')
    return el is not None and az is not None and (el, az) != (0, 0)


def merge_signals(entries):
    """Return one entry per satellite.

    With a multi-band receiver gpsd lists a satellite once per signal, for
    example L1 and L5. The merged entry is the strongest signal, preferring
    signals used in the fix, and lists all of them under "signals". Satellites
    with a single signal are left as they are.
    """
    groups = {}
    for index, entry in enumerate(entries):
        key = satellite_key(entry)
        # An unidentified satellite must not be merged with another one
        groups.setdefault(('unknown', index) if key is None else key, []).append(entry)

    satellites = []
    for signals in groups.values():
        if len(signals) == 1:
            satellites.append(signals[0])
            continue
        best = max(signals, key=lambda s: (bool(s.get('used')), s.get('ss') or 0))
        # Without a position the satellite would be missing from the sky plot.
        # All signals come from the same satellite, so any of them will do.
        position = next((s for s in (best, *signals) if has_position(s)), {})
        satellites.append({
            **best,
            **{key: position[key] for key in ('el', 'az') if key in position},
            # Without a sigid the signal is either 0 or unknown to gpsd, so it is
            # left out here too
            'signals': [
                {key: s[key] for key in ('sigid', 'ss', 'used') if key in s}
                for s in signals
            ],
        })
    return satellites


def process_gps_data():
    """Process GPS satellite data and output enhanced JSON"""

    try:
        gps_file = os.path.join(SCRIPT_DIR, 'gps.json')
        if not os.path.exists(gps_file):
            print("GPS data file not found", file=sys.stderr)
            return None

        with open(gps_file) as f:
            gps_data = json.load(f)

        # Extract satellite information, one entry per satellite
        satellites = merge_signals(gps_data.get('satellites', []))

        # Calculate additional metrics
        total_satellites = len(satellites)
        used_satellites = len([s for s in satellites if s.get('used', False)])

        # GNSS breakdown
        gnss_counts = {
            name: len([s for s in satellites if s.get('gnssid') == gnssid])
            for gnssid, name in sorted(GNSS_IDS.items())
        }

        # Signal strength average for used satellites
        used_sats = [s for s in satellites if s.get('used', False)]
        avg_signal_strength = 0
        if used_sats:
            signal_strengths = [s.get('ss', 0) for s in used_sats if s.get('ss') is not None]
            if signal_strengths:
                avg_signal_strength = sum(signal_strengths) / len(signal_strengths)

        satellite_ratio = (
            used_satellites / total_satellites * 100 if total_satellites > 0 else 0
        )

        # Enhanced GPS data
        enhanced_data = {
            'timestamp': gps_data.get('time'),
            'total_satellites': total_satellites,
            'used_satellites': used_satellites,
            'satellite_ratio': satellite_ratio,
            'avg_signal_strength': round(avg_signal_strength, 2),
            'gnss_breakdown': gnss_counts,
            'dop_values': {
                'hdop': gps_data.get('hdop'),
                'vdop': gps_data.get('vdop'),
                'pdop': gps_data.get('pdop'),
                'gdop': gps_data.get('gdop'),
                'tdop': gps_data.get('tdop'),
                'xdop': gps_data.get('xdop'),
                'ydop': gps_data.get('ydop')
            },
            'satellites': satellites
        }

        return enhanced_data

    except Exception as e:
        print(f"Error processing GPS data: {e}", file=sys.stderr)
        return None


if __name__ == "__main__":
    data = process_gps_data()
    if data:
        print(json.dumps(data, indent=2))
    else:
        sys.exit(1)
