#!/usr/bin/env python3
"""Pomiar balansu (spec 23): wiele partii z testowym graczem w kilku procesach Godota naraz.

Przykłady:
    python3 tools/balance/measure.py passive builder pious both feasting helping active goal
    python3 tools/balance/measure.py goal --religion islam
Domyślnie 50 ziaren na każdą z 7 religii gracza, czyli 350 partii na tryb.
Ten sam kod i te same ziarna dają te same partie; poznasz to po takim samym odcisku.
Po zmianie zasad partie toczą się inaczej od pierwszej różnicy, więc porównuj wyniki z wielu partii, a nie pojedyncze ziarna.
Kod wyjścia 1: partii jest mniej, niż powinno być, albo był błąd skryptu.
"""
import argparse
import collections
import hashlib
import os
import statistics
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

MODES = ["passive", "builder", "pious", "both", "feasting", "helping", "active", "goal"]
RELIGIONS = ["islam", "western_christianity", "eastern_christianity", "zoroastrianism",
             "coptic_christianity", "arabian_paganism", "slavic_paganism"]
SEEDS = 50
SEEDS_PER_PROCESS = 5
PROCESS_TIMEOUT = 600  # sekundy
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def run_chunk(root, mode, religion, first, last):
    """Zwraca (wiersze partii, błędy)."""
    command = ["godot", "--headless", "--path", root, "-s", "res://tools/balance/measure.gd",
               "--", mode, religion, str(first), str(last)]
    try:
        run = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, timeout=PROCESS_TIMEOUT)
    except subprocess.TimeoutExpired:
        return [], [f"przekroczony czas: {mode} {religion} {first}-{last}"]
    lines = run.stdout.splitlines()
    games = [line.split("|")[1:] for line in lines if line.startswith("G|")]
    errors = [line for line in lines if "SCRIPT ERROR" in line or "Parse Error" in line or "String formatting" in line]
    if run.returncode != 0:
        errors.append(f"kod wyjścia {run.returncode}: {mode} {religion} {first}-{last}\n" + "\n".join(lines[-5:]))
    return games, errors


def report(mode, games, errors, expected):
    print(f"\n== {mode}: partii {len(games)} z {expected}, błędy skryptu {len(errors)}")
    for error in sorted(set(errors))[:10]:
        print("  !", error)
    if len(games) < 2:
        return
    print("  odcisk:", hashlib.sha256("\n".join(sorted("|".join(game) for game in games)).encode()).hexdigest()[:12])
    # religia gracza, ziarno, zwycięzca, powód, tura, czy własne, zabici stron, zabici pomagających, świątynie, utracone,
    # kataklizmy, zmarli w nich, modlitwy, wysłuchane, przywróceni, pomoce, nawrócenia i święta
    turns = [int(game[4]) for game in games]
    low, median, high = statistics.quantiles(turns, n=4)
    print(f"  tura końca: mediana {median:g}, kwartyle {low:g} i {high:g}")
    winners = collections.Counter(game[2] for game in games)
    print("  zwycięzcy:", ", ".join(f"{who} {count} ({100 * count / len(games):.0f}%)"
                                    for who, count in winners.most_common()))
    own = collections.Counter(game[2] for game in games if game[5] == "1")
    print("  własne:", dict(own.most_common()), "razem", sum(own.values()))
    shared = collections.defaultdict(collections.Counter)
    for game in games:
        if game[5] != "1":
            shared[game[3]][game[2]] += 1
    print("  wspólne:")
    for reason, by_winner in sorted(shared.items(), key=lambda item: -sum(item[1].values())):
        print(f"    {reason} {sum(by_winner.values())}: {dict(by_winner.most_common())}")
    mine = [game for game in games if game[0] == game[2]]
    print("  gracz wygrywa własnym:", dict(collections.Counter(game[0] for game in mine if game[5] == "1")))
    print(f"  gracz wygrywa razem: {len(mine)} ({100 * len(mine) / len(games):.0f}%)",
          dict(collections.Counter(game[0] for game in mine)))
    means = [statistics.mean(int(game[column]) for game in games) for column in range(6, 10)]
    print("  średnio na partię: zabici stron {:.0f}, zabici pomagających {:.0f}, "
          "świątynie {:.1f}, utracone {:.1f}".format(*means))
    means = [statistics.mean(int(game[column]) for game in games) for column in range(10, 16)]
    print("  średnio na partię: kataklizmy {:.1f}, zmarli w nich {:.0f}, modlitwy {:.1f}, "
          "wysłuchane {:.1f}, przywróceni {:.0f}, pomoce {:.1f}".format(*means))
    spread = collections.defaultdict(lambda: [0, 0, 0])
    for game in games:
        for entry in filter(None, game[16].split(",")):
            religion, *counts = entry.split(":")
            spread[religion] = [total + int(count) for total, count in zip(spread[religion], counts)]
    print("  średnio na partię, nawrócone prowincje (w tym przez kulturę) i święta:")
    for religion in RELIGIONS + sorted(set(spread) - set(RELIGIONS)):
        converted, by_culture, feasts = (total / len(games) for total in spread.get(religion, [0, 0, 0]))
        print(f"    {religion}: nawrócone {converted:.2f} (kulturą {by_culture:.2f}), święta {feasts:.2f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("modes", nargs="+", choices=MODES, metavar="TRYB", help=", ".join(MODES))
    parser.add_argument("--religion", action="append", choices=RELIGIONS, help="religia gracza (można powtórzyć)")
    parser.add_argument("--seeds", type=int, default=SEEDS, help=f"ziaren na religię (domyślnie {SEEDS})")
    parser.add_argument("--root", default=ROOT, help="katalog projektu")
    args = parser.parse_args()
    religions = args.religion or RELIGIONS
    workers = max(1, (os.cpu_count() or 4) - 2)
    expected = len(religions) * args.seeds
    failed = False
    with ThreadPoolExecutor(workers) as pool:
        for mode in args.modes:
            started = time.time()
            chunks = [(args.root, mode, religion, first, min(first + SEEDS_PER_PROCESS, args.seeds))
                      for religion in religions for first in range(0, args.seeds, SEEDS_PER_PROCESS)]
            results = list(pool.map(lambda chunk: run_chunk(*chunk), chunks))
            games = [game for found, _ in results for game in found]
            errors = [error for _, found in results for error in found]
            report(mode, games, errors, expected)
            print(f"  czas {time.time() - started:.0f} s, procesów naraz {workers}")
            failed = failed or len(games) != expected or bool(errors)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
