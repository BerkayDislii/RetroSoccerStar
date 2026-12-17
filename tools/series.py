#!/usr/bin/env python3
"""Paralel maç serisi: yapay zekâ - yapay zekâ maçlarını çekirdeklere dağıtır, istatistikleri toplar.
Kullanım: tools/series.py N RA RB STIL_A STIL_B [ZORLUK_A ZORLUK_B] [--seed S] [--json dosya]
"""
import json, os, subprocess, sys, statistics as st
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, ".toolchain/godot/Godot_v4.7.2-stable_linux.x86_64")

def run_batch(test, args):
    cmd = [GODOT, "--headless", "--path", os.path.join(ROOT, "game"), "-s", "res://tests/run.gd", "--", test] + [str(a) for a in args]
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    for l in out.splitlines():
        if l.startswith("RSS_STALL") or "SCRIPT ERROR" in l: print(l)
    return [json.loads(l[9:]) for l in out.splitlines() if l.startswith("RSS_JSON ")]

def run_parallel(test, n, seed0, rest, procs=None):
    procs = procs or min(14, os.cpu_count() or 4, n)
    per = [n // procs + (1 if i < n % procs else 0) for i in range(procs)]
    jobs, s = [], seed0
    for c in per:
        if c > 0:
            jobs.append((test, [c, s] + rest)); s += c
    res = []
    with ThreadPoolExecutor(len(jobs)) as ex:
        for r in ex.map(lambda j: run_batch(*j), jobs):
            res += r
    return res

def summarize(res, label=""):
    n = len(res)
    w0 = sum(1 for r in res if r["score"][0] > r["score"][1]); w1 = sum(1 for r in res if r["score"][0] < r["score"][1])
    g0 = sum(r["score"][0] for r in res) / n; g1 = sum(r["score"][1] for r in res) / n
    to = sum(1 for r in res if r["timeout"])
    print(f"{label} n={n}  A galibiyet {w0} / berabere {n-w0-w1} / B galibiyet {w1}   gol ort {g0:.2f} - {g1:.2f}   zaman aşımı {to}")
    if "gh" in res[0]:
        gh = [sum(r["gh"][i] for r in res) for i in range(4)]
        print(f"  goller: A ilk yarı {gh[0]}, A ikinci yarı {gh[1]}, B ilk yarı {gh[2]}, B ikinci yarı {gh[3]}")
    keys = ["poss%", "shots", "on_target", "passes", "pass%", "seq_avg", "pass_seq_max", "final_third_entries", "attacks_center", "attacks_wing",
            "ft_time_s", "ft_shots", "box_entries", "ft_lost_tackle", "ft_lost_pass", "ft_keeper", "ft_out", "shots_box", "shot_dist_avg", "goals_box", "headers", "blocked", "crosses", "cross_ok", "through", "through_ok", "long_balls", "lob_ok", "lost_tackle", "lost_intercept", "back_passes", "corners", "fouls", "offsides", "yellows", "reds", "saves", "tackles",
            "dribble_out", "sprint_time", "press_time", "end_stamina", "dist"]
    rows = {}
    for k in keys:
        v = [[], []]
        for r in res:
            tot = max(1, r["stats"][0]["poss"] + r["stats"][1]["poss"])
            for t in (0, 1):
                s_ = r["stats"][t]
                if k == "poss%": v[t].append(100 * s_["poss"] / tot)
                elif k == "pass%": v[t].append(100 * s_["pass_ok"] / max(1, s_["passes"]))
                elif k == "shot_dist_avg": v[t].append(s_["shot_dist"] / max(1, s_["shots"]))
                elif k == "ft_time_s": v[t].append(s_["ft_time"] / 60.0)
                elif k == "seq_avg": v[t].append(s_["pass_seq_sum"] / max(1, s_["pass_seq_n"]))
                else: v[t].append(s_[k])
        rows[k] = (st.mean(v[0]), st.mean(v[1]))
        print(f"  {k:22s} {rows[k][0]:9.2f} {rows[k][1]:9.2f}")
    return rows

if __name__ == "__main__":
    a = [x for x in sys.argv[1:]]
    seed = 0; jpath = None
    if "--seed" in a:
        i = a.index("--seed"); seed = int(a[i + 1]); del a[i:i + 2]
    if "--json" in a:
        i = a.index("--json"); jpath = a[i + 1]; del a[i:i + 2]
    n = int(a[0]); rest = a[1:] if len(a) > 1 else ["65", "65", "dengeli", "dengeli"]
    res = run_parallel("batch", n, seed, rest)
    summarize(res, f"SERİ {' '.join(rest)}")
    if jpath:
        json.dump(res, open(jpath, "w"))
