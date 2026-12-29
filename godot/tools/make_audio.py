"""Writes the sounds and tunes. Needs: pip install numpy soundfile. Run: python tools/make_audio.py"""
import os

import numpy as np
import soundfile as sf

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
rng = np.random.default_rng(5)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def fade(x, attack=.004, release=.02):
    a, r = int(RATE * attack), int(RATE * release)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r)
    return x


def noise(seconds, smooth):
    x = rng.normal(size=int(RATE * seconds) + smooth)
    return np.convolve(x, np.ones(smooth) / smooth, "valid")[:int(RATE * seconds)] * np.sqrt(smooth)


def glide(start, end, seconds):
    return np.sin(2 * np.pi * np.cumsum(np.linspace(start, end, int(RATE * seconds))) / RATE)


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def ring(freq, seconds, partials, decay):
    x = t(seconds)
    return sum(a * np.sin(2 * np.pi * freq * m * x) * np.exp(-x * decay * (1 + i * .5)) for i, (m, a) in enumerate(partials))


def mix(length, *parts):
    out = np.zeros(int(RATE * length))
    for at, x in parts:
        i = int(RATE * at)
        x = x[:len(out) - i]
        out[i:i + len(x)] += x
    return out


def save(name, x, loud=.7, folder="sounds"):
    x = x / np.abs(x).max() * loud
    if folder == "sounds":
        sf.write(os.path.join(OUT, folder, name + ".wav"), fade(x), RATE, subtype="PCM_16")
    else:
        # Written in pieces: libsndfile's Vorbis writer can crash on one long buffer.
        with sf.SoundFile(os.path.join(OUT, folder, name + ".ogg"), "w", RATE, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), RATE):
                f.write(x[i:i + RATE])


BELL = [(1, 1), (2.76, .5), (5.4, .25), (8.9, .12)]
METAL = [(1, 1), (1.59, .6), (2.41, .5), (3.7, .25)]
WOOD = [(1, 1), (2.6, .3)]


def pluck(note, seconds=.35):
    return ring(hz(note), seconds, [(1, 1), (2, .45), (3, .2), (4, .08)], 9)


def sounds():
    e = lambda s, d: np.exp(-t(s) * d)
    save("chop", mix(.22, (0, noise(.09, 3) * e(.09, 45) * .8), (.045, ring(150, .16, WOOD, 28) * 1.4), (.045, noise(.05, 12) * e(.05, 70))))
    save("clink", ring(1180, .5, METAL, 11), .35)
    save("bell", mix(1.1, (0, ring(1568, 1.1, BELL, 5)), (.13, ring(1568, .9, BELL, 5) * .7)), .4)
    chirp = lambda a, b, s: glide(a, b, s) * np.sin(np.pi * np.linspace(0, 1, int(RATE * s)))
    save("happy", mix(.42, (0, chirp(1300, 2100, .12)), (.15, chirp(1500, 2500, .16))), .35)
    save("sad", mix(.5, (0, chirp(1300, 900, .18)), (.22, chirp(1050, 620, .26))), .35)
    save("perfect", mix(.9, *[(i * .075, pluck(n, .6)) for i, n in enumerate((72, 76, 79, 84))]), .5)
    save("bin", mix(.4, (0, ring(95, .3, WOOD, 16)), (.02, noise(.3, 20) * e(.3, 16) * .7)), .6)
    save("tap", ring(520, .09, WOOD, 45), .4)
    save("wheel", mix(.4, (.12, ring(110, .28, WOOD, 18)), (.12, noise(.08, 30) * e(.08, 50))), .7)
    save("win", mix(1.7, *[(at, pluck(n, .8)) for at, n in ((0, 67), (.13, 72), (.26, 76), (.39, 79), (.62, 76), (.75, 84), (.75, 72), (.75, 79))]), .55)
    save("lose", mix(1.5, *[(i * .24, pluck(n, .8)) for i, n in enumerate((67, 66, 65, 60))]), .5)
    # A cross little "hmph".
    save("huff", mix(.2, (0, chirp(880, 560, .07)), (.08, chirp(720, 430, .11) * (1 + .6 * np.sin(2 * np.pi * 42 * t(.11))))), .3)
    save("first_cut", mix(1.5, *[(i * .06, pluck(n, .5) * .7) for i, n in enumerate((67, 72, 76, 79, 84))],
        *[(.34, pluck(n, 1)) for n in (72, 76, 79, 84)], *[(.34 + i * .09, ring(hz(n), .7, BELL, 6) * .3) for i, n in enumerate((96, 100, 103, 108))]), .55)


def reed(note, seconds):
    """A small accordion: two reeds slightly out of tune."""
    x = t(seconds)
    f = hz(note)
    tone = sum(np.sin(2 * np.pi * f * d * k * x) / k ** 1.5 for d in (1, 1.004) for k in range(1, 7))
    return fade(tone * (1 - .25 * np.linspace(0, 1, len(x))), .03, .06)


def tune(name, beat, chords, melody, beats=3):
    """Oom-pah-pah under a melody. Every tail wraps to the start, so it loops cleanly."""
    length = len(chords) * beats * beat
    out = np.zeros(int(RATE * length))

    def add(at, x, loud):
        i = (int(RATE * at) + np.arange(len(x))) % len(out)
        np.add.at(out, i, x * loud)

    for bar, (root, third, fifth) in enumerate(chords):
        at = bar * beats * beat
        add(at, pluck(root - 24, .7), .75)
        for b in range(1, beats):
            for n in (root - 12, third - 12, fifth - 12):
                add(at + b * beat, pluck(n, .22), .16)
    at = 0
    for note, long in melody:
        if note:
            add(at * beat, reed(note, long * beat * .94), .17)
            add(at * beat, pluck(note + 12, .3), .10)
        at += long
    assert at == len(chords) * beats, (name, at, len(chords) * beats)
    save(name, out, .5, "music")


C, F, G, Am, Dm, E = (60, 64, 67), (65, 69, 72), (67, 71, 74), (57, 60, 64), (62, 65, 69), (64, 68, 71)


def music():
    tune("shop", .33, [C, C, G, G, F, C, G, C, Am, Am, E, E, F, C, G, C], [
        (67, 1), (72, 1), (76, 1), (76, 2), (74, 1), (74, 1), (71, 1), (67, 1), (71, 3),
        (69, 1), (72, 1), (77, 1), (76, 2), (72, 1), (74, 1), (76, 1), (74, 1), (72, 3),
        (69, 1), (72, 1), (76, 1), (81, 2), (76, 1), (80, 1), (76, 1), (71, 1), (76, 3),
        (77, 1), (76, 1), (74, 1), (76, 2), (72, 1), (71, 1), (74, 1), (71, 1), (72, 2), (0, 1)])
    tune("menu", .46, [C, Am, Dm, G, C, Am, F, G, F, G, C, Am, Dm, G, C, C], [
        (64, 2), (67, 1), (72, 3), (69, 2), (65, 1), (67, 3), (64, 1), (67, 1), (72, 1), (76, 3),
        (74, 1), (72, 1), (69, 1), (71, 3), (69, 2), (72, 1), (74, 2), (71, 1), (72, 1), (67, 1), (64, 1), (69, 3),
        (65, 2), (69, 1), (67, 2), (71, 1), (72, 3), (0, 3)])


if __name__ == "__main__":
    sounds()
    music()
