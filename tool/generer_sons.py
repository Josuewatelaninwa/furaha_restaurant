"""Fabrique les sons des appels des tables (assets/sounds/).

Les sons sont calculés ici, note par note (ondes sinusoïdales avec une
harmonique douce, comme une petite cloche) : ils sont créés pour le projet,
sans aucun échantillon repris ailleurs, donc libres de droits.

Format : WAV PCM 16 bits, mono, 22 050 Hz, lisible sur Android, iOS et dans
les navigateurs. Chaque fichier pèse moins de 50 Ko.

Utilisation (depuis la racine du projet) :
    python tool/generer_sons.py
"""

import math
import struct
import wave
from pathlib import Path

RATE = 22050
PEAK = 0.7  # environ -3 dB : fort et net, sans saturer
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def bell(freq: float, duration: float, decay: float) -> list[float]:
    """Une note de cloche : attaque de 5 ms, puis extinction progressive."""
    samples = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        attack = min(1.0, t / 0.005)
        envelope = attack * math.exp(-t * decay)
        tone = (
            math.sin(2 * math.pi * freq * t)
            + 0.35 * math.sin(2 * math.pi * 2 * freq * t)
            + 0.10 * math.sin(2 * math.pi * 3 * freq * t)
        )
        samples.append(envelope * tone)
    # Dernières 10 ms ramenées à zéro : aucun « clic » en fin de note.
    fade = int(RATE * 0.010)
    for k in range(fade):
        samples[-1 - k] *= k / fade
    return samples


def sequence(notes: list[tuple[float, float, float, float]]) -> list[float]:
    """Enchaîne des notes (fréquence, début, durée, extinction), mélangées."""
    end = max(start + duration for _, start, duration, _ in notes)
    mix = [0.0] * int(RATE * end)
    for freq, start, duration, decay in notes:
        offset = int(RATE * start)
        for i, value in enumerate(bell(freq, duration, decay)):
            mix[offset + i] += value
    top = max(abs(v) for v in mix)
    return [v / top * PEAK for v in mix]


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(
            b"".join(struct.pack("<h", int(v * 32767)) for v in samples)
        )
    print(f"{path.name} : {path.stat().st_size / 1024:.1f} Ko")


# Appel d'un serveur : « ding-dong » descendant, deux notes (mi 6, do 6).
write(
    "appel-serveur.wav",
    sequence([(1318.5, 0.00, 0.30, 9.0), (1046.5, 0.18, 0.42, 6.0)]),
)

# Demande d'addition : trois notes montantes rapides (do 6, mi 6, sol 6),
# comme la clochette d'une caisse.
write(
    "demande-addition.wav",
    sequence(
        [
            (1046.5, 0.00, 0.16, 14.0),
            (1318.5, 0.11, 0.16, 14.0),
            (1568.0, 0.22, 0.40, 7.0),
        ]
    ),
)
