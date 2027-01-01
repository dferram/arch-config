#!/usr/bin/env python3
"""
Real-time 24-band Stereo Center-Outward Audio Spectrum Analyzer for Quickshell MediaWidget.
Captures live stereo PCM from PipeWire (`pw-record --raw`) and maps 12 musical octave bands
per channel from the center outward:
  [L_high ... L_mid ... L_bass | R_bass ... R_mid ... R_high]
Uses classic hi-fi equal-loudness weighting + hybrid per-band/global AGC so bass in the
center and vocals/guitars/cymbals toward the sides all move expressively with the music.
"""

import os
import select
import signal
import subprocess
import sys
import time

import numpy as np

HALF_BARS = 12
BARS = HALF_BARS * 2  # 24 bars total
RATE = 22050
CHANNELS = 2
CHUNK_FRAMES = 700    # ~31.7 ms capture window
PROCESS_EVERY = 2     # emit every 2nd chunk → ~15.7 FPS (half the CPU of 31.5 FPS)
BYTE_COUNT = CHUNK_FRAMES * CHANNELS * 2
MAX_RANGE = 36
SILENCE_RMS = 10.0    # chunk RMS below this counts as silence
SWITCH_AFTER_S = 2.0  # sustained silence on pw-record → rebind via parec

signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
signal.signal(signal.SIGINT, lambda *_: sys.exit(0))


def get_active_monitor() -> str:
    try:
        sink_inputs = subprocess.check_output(
            ["pactl", "list", "sink-inputs", "short"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
        )
        active_sink_ids = [
            line.split()[1] for line in sink_inputs.splitlines() if len(line.split()) >= 2
        ]
        if active_sink_ids:
            sinks = subprocess.check_output(
                ["pactl", "list", "sinks", "short"],
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=1.5,
            )
            for line in sinks.splitlines():
                parts = line.split()
                if len(parts) >= 2 and parts[0] in active_sink_ids:
                    return f"{parts[1]}.monitor"
    except Exception:
        pass

    try:
        default_sink = subprocess.check_output(
            ["pactl", "get-default-sink"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
        ).strip()
        if default_sink:
            return f"{default_sink}.monitor"
    except Exception:
        pass
    return "@DEFAULT_MONITOR@"


def read_exact(stream, n: int, timeout: float = 0.0) -> bytes:
    """Read exactly n bytes from a raw stream.

    With timeout > 0, returns early (short) if the stream stalls — a suspended
    PipeWire monitor produces no samples at all, so a plain read() would block
    forever and freeze the analyzer."""
    buf = bytearray()
    fd = stream.fileno()
    deadline = time.monotonic() + timeout if timeout > 0 else None
    while len(buf) < n:
        if deadline is not None:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            if not select.select([fd], [], [], remaining)[0]:
                break
        chunk = os.read(fd, n - len(buf))
        if not chunk:
            break
        buf.extend(chunk)
    return bytes(buf)


def spawn_capture(use_parec: bool):
    """Open one raw PCM capture stream.

    pw-record binds the DEFAULT sink's monitor; parec binds the monitor of the
    sink that currently has active playback inputs. A successfully opened stream
    may still deliver pure silence if the bound monitor is idle, so callers
    should verify RMS, not just readability.
    Returns (proc, first_chunk) or (None, b"")."""
    if use_parec:
        monitor = get_active_monitor()
        cmd = [
            "parec",
            f"--device={monitor}",
            "--raw",
            "--format=s16le",
            f"--rate={RATE}",
            f"--channels={CHANNELS}",
        ]
    else:
        cmd = [
            "pw-record",
            "--raw",
            f"--rate={RATE}",
            f"--channels={CHANNELS}",
            "--format=s16",
            "-P",
            "stream.capture.sink=true",
            "-",
        ]
    try:
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        first = read_exact(p.stdout, BYTE_COUNT, timeout=2.0)
        if len(first) == BYTE_COUNT:
            return p, first
        p.kill()
        try:
            p.wait(timeout=1.0)
        except Exception:
            pass
    except Exception:
        pass
    return None, b""


def open_audio_stream():
    """Returns (proc, first_chunk, using_parec)."""
    for use_parec in (False, True):
        proc, first = spawn_capture(use_parec)
        if proc is not None:
            return proc, first, use_parec
    return None, b"", False


def main() -> None:
    proc, first_chunk, using_parec = open_audio_stream()
    if proc is None:
        return

    # ~2s of silent processed frames on the pw-record/default-monitor path
    # means the bound monitor is likely idle while audio plays elsewhere.
    switch_after_frames = max(1, int(SWITCH_AFTER_S * RATE / CHUNK_FRAMES / PROCESS_EVERY))
    silent_frames = 0

    window = np.hanning(CHUNK_FRAMES)
    freqs = np.fft.rfftfreq(CHUNK_FRAMES, 1.0 / RATE)

    # 12 musical bands from 48 Hz (kick/bass in center) to 6200 Hz (cymbals/air at edges)
    edges = np.geomspace(48.0, 6200.0, HALF_BARS + 1)
    masks = []
    center_freqs = []
    for i in range(HALF_BARS):
        m = (freqs >= edges[i]) & (freqs < edges[i + 1])
        if not np.any(m):
            idx = int(np.argmin(np.abs(freqs - (edges[i] + edges[i + 1]) * 0.5)))
            m[idx] = True
        masks.append(m)
        center_freqs.append(np.sqrt(edges[i] * edges[i + 1]))

    # Classic hi-fi pink-noise / Fletcher-Munson compensation (+3.5 dB/oct)
    # so mids, guitars, snares & hi-hats on the sides are lively instead of flat
    eq_weight = np.power(np.array(center_freqs) / 120.0, 0.48)

    prev = np.zeros(BARS, dtype=np.float64)
    band_peaks = np.full(BARS, 18.0, dtype=np.float64)
    global_peak = 22.0

    try:
        raw = first_chunk
        frame_idx = 0
        while True:
            if not raw or len(raw) < BYTE_COUNT:
                break

            frame_idx += 1
            if frame_idx % PROCESS_EVERY:
                raw = read_exact(proc.stdout, BYTE_COUNT, timeout=3.0)
                continue

            interleaved = np.frombuffer(raw, dtype=np.int16).astype(np.float64)
            left_pcm = interleaved[0::2]
            right_pcm = interleaved[1::2]
            rms = float(np.sqrt(0.5 * (np.mean(left_pcm * left_pcm) + np.mean(right_pcm * right_pcm))))

            if rms < SILENCE_RMS:
                prev = np.maximum(0.0, prev * 0.76 - 1.9)
                silent_frames += 1
                if not using_parec and silent_frames >= switch_after_frames:
                    # Default-sink monitor is probably bound to an idle/virtual
                    # sink while audio plays elsewhere — rebind via parec to the
                    # monitor of the sink with active playback inputs.
                    alt, _first = spawn_capture(True)
                    if alt is not None:
                        proc.kill()  # may be write-blocked on the unread pipe; SIGTERM can stall
                        try:
                            proc.wait(timeout=1.0)
                        except Exception:
                            pass
                        proc = alt
                        using_parec = True
                    silent_frames = 0
            else:
                silent_frames = 0
                mag_l = np.abs(np.fft.rfft(left_pcm * window))
                mag_r = np.abs(np.fft.rfft(right_pcm * window))

                bands_l = np.array([np.sqrt(np.mean(mag_l[m] ** 2)) for m in masks]) * eq_weight
                bands_r = np.array([np.sqrt(np.mean(mag_r[m] ** 2)) for m in masks]) * eq_weight

                # Compress dynamic range (vintage LED VU/spectrum feel)
                bands_l = np.power(np.maximum(0.0, bands_l), 0.62)
                bands_r = np.power(np.maximum(0.0, bands_r), 0.62)

                # Center-outward layout:
                # [L_11 ... L_0 | R_0 ... R_11]  (bass/kick at indices 11 & 12, highs at 0 & 23)
                combined = np.concatenate([bands_l[::-1], bands_r])

                # Gentle spatial smoothing across neighbors (kept light so transients stay defined)
                sm = combined.copy()
                sm[1:-1] = 0.20 * combined[:-2] + 0.60 * combined[1:-1] + 0.20 * combined[2:]
                combined = sm

                frame_hi = float(np.percentile(combined, 90))
                if frame_hi > global_peak:
                    global_peak = global_peak * 0.906 + frame_hi * 0.094
                else:
                    global_peak = max(10.0, global_peak * 0.992)

                # Smooth per-band + global AGC
                higher = combined > band_peaks
                band_peaks = np.where(
                    higher,
                    band_peaks * 0.917 + combined * 0.083,
                    np.maximum(7.0, band_peaks * 0.992),
                )
                ref = 0.55 * global_peak + 0.45 * band_peaks

                # Subtle natural taper from center toward outer edges + softer headroom
                taper = 0.78 + 0.22 * np.sin(np.linspace(0.12, np.pi - 0.12, BARS))
                norm = np.clip((combined / (ref * 1.38)) * MAX_RANGE * taper, 0.0, float(MAX_RANGE * 0.80))

                # Snappy attack on beats + controlled floating release (punchy, not jerky)
                # Constants rescaled for ~15.7 fps emission so wall-clock response is preserved
                rising = norm >= prev
                prev = np.where(
                    rising,
                    prev * 0.72 + norm * 0.28,
                    np.maximum(0.0, prev * 0.86 + norm * 0.14 - 0.55),
                )

            line = ";".join(str(int(round(v))) for v in prev)
            sys.stdout.write(line + "\n")
            sys.stdout.flush()

            raw = read_exact(proc.stdout, BYTE_COUNT, timeout=3.0)
    finally:
        try:
            proc.kill()
            proc.wait(timeout=1.0)
        except Exception:
            pass


if __name__ == "__main__":
    main()
