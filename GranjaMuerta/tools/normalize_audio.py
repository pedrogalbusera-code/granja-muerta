#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
normalize_audio.py — Empareja loudness, recorta silencios y convierte a .ogg.

Es el paso 2 de SONIDOS.md: "script que empareja volumen (loudness), recorta
silencios y convierte todo a .ogg — para que ningun sonido reviente mas fuerte
que otro". Sirve tanto para los placeholders sinteticos (make_sfx.py) como para
archivos REALES que baje/genere Lau despues (wav, mp3, flac, ogg — cualquier cosa
que lea ffmpeg).

Que hace, por archivo:
  1. Decodifica a mono 44.1k con ffmpeg (acepta cualquier formato de entrada).
  2. Recorta silencio al principio y al final (umbral -50 dBFS, con padding).
  3. Normaliza loudness por RMS a un objetivo comun (-20 dBFS) con techo de pico
     (-1 dBFS) para que NINGUN archivo quede mas fuerte que otro NI clippee.
     (La mezcla RELATIVA entre sonidos la aplica el motor via base_db en
     data/audio.json — aca solo igualamos el material de origen.)
  4. Exporta .ogg (libvorbis) espejando la estructura de carpetas de entrada.

Uso:
  python tools/normalize_audio.py <indir> <assets/audio>
  python tools/normalize_audio.py <indir> <assets/audio> --target -20 --peak -1

La estructura <indir>/<familia>/<nombre>.wav  ->  <outdir>/<familia>/<nombre>.ogg
"""
import os, sys, glob, subprocess, tempfile, argparse
import numpy as np
from scipy.io import wavfile

SR = 44100
FFMPEG = "ffmpeg"

def db_to_lin(db):  return 10.0 ** (db / 20.0)
def lin_to_db(x):   return 20.0 * np.log10(max(x, 1e-9))

def decode_to_mono(path):
    """ffmpeg -> WAV mono 44.1k -> numpy float64 en [-1,1]."""
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False)
    tmp.close()
    subprocess.run([FFMPEG, "-y", "-v", "error", "-i", path,
                    "-ac", "1", "-ar", str(SR), tmp.name],
                   check=True)
    sr, data = wavfile.read(tmp.name)
    os.unlink(tmp.name)
    if data.dtype.kind == "i":
        data = data.astype(np.float64) / float(np.iinfo(data.dtype).max)
    elif data.dtype.kind == "u":
        data = (data.astype(np.float64) - 128) / 128.0
    else:
        data = data.astype(np.float64)
    if data.ndim > 1:
        data = data.mean(axis=1)
    return data

def trim_silence(x, thresh_db=-50.0, pad_ms=6.0):
    thr = db_to_lin(thresh_db)
    idx = np.where(np.abs(x) > thr)[0]
    if len(idx) == 0:
        return x
    pad = int(SR * pad_ms / 1000.0)
    a = max(0, idx[0] - pad)
    b = min(len(x), idx[-1] + pad)
    return x[a:b]

def normalize_loudness(x, target_db=-20.0, peak_db=-1.0):
    rms = np.sqrt(np.mean(x ** 2))
    if rms < 1e-9:
        return x
    gain = db_to_lin(target_db) / rms          # llevar RMS al objetivo
    peak = np.max(np.abs(x)) * gain
    ceil = db_to_lin(peak_db)
    if peak > ceil:                            # techo de pico: no clippear
        gain *= ceil / peak
    return x * gain

def fade_edges(x, ms=3.0):
    n = int(SR * ms / 1000.0)
    n = min(n, len(x) // 2)
    if n <= 0:
        return x
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x

def encode_ogg(x, out_path, quality=5):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    tmp = tempfile.NamedTemporaryFile(suffix=".wav", delete=False)
    tmp.close()
    pcm = np.clip(x, -1.0, 1.0)
    wavfile.write(tmp.name, SR, (pcm * 32767.0).astype("<i2"))
    subprocess.run([FFMPEG, "-y", "-v", "error", "-i", tmp.name,
                    "-c:a", "libvorbis", "-q:a", str(quality), out_path],
                   check=True)
    os.unlink(tmp.name)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("indir")
    ap.add_argument("outdir")
    ap.add_argument("--target", type=float, default=-20.0, help="RMS objetivo dBFS")
    ap.add_argument("--peak", type=float, default=-1.0, help="techo de pico dBFS")
    ap.add_argument("--quality", type=int, default=5, help="calidad libvorbis 0-10")
    args = ap.parse_args()

    exts = ("*.wav", "*.mp3", "*.flac", "*.ogg", "*.aiff", "*.m4a")
    files = []
    for e in exts:
        files += glob.glob(os.path.join(args.indir, "**", e), recursive=True)
    files = sorted(set(files))
    if not files:
        print("normalize_audio: no encontre audio en " + args.indir); return 1

    n = 0
    for f in files:
        rel = os.path.relpath(f, args.indir)
        rel_ogg = os.path.splitext(rel)[0] + ".ogg"
        out = os.path.join(args.outdir, rel_ogg)
        x = decode_to_mono(f)
        x = trim_silence(x)
        x = normalize_loudness(x, args.target, args.peak)
        x = fade_edges(x, 3.0)
        encode_ogg(x, out, args.quality)
        dur = len(x) / SR * 1000
        print("  %-28s -> %-34s %6.1fms" % (rel, rel_ogg, dur))
        n += 1
    print("normalize_audio: %d archivos -> %s (RMS %.0f dB, pico<=%.0f dB)"
          % (n, args.outdir, args.target, args.peak))
    return 0

if __name__ == "__main__":
    sys.exit(main())
