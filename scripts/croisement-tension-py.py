#!/usr/bin/env python3
"""Produit Tests/TensionCoreTests/croisement.json : séries aléatoires FICTIVES et résultats calculés par
tension.py (moyennes, niveau, fmt, statistiques), pour vérifier que l'application calcule exactement pareil.

Usage : python3 scripts/croisement-tension-py.py <chemin de tension.py> [graine]
"""
import importlib.util
import json
import random
import sys

spec = importlib.util.spec_from_file_location("tension", sys.argv[1])
T = importlib.util.module_from_spec(spec)
spec.loader.exec_module(T)
rnd = random.Random(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
import datetime as dt


def serie_aleatoire(debut):
    s = T.serie_inventee(debut, rnd, rnd.randint(110, 150), rnd.randint(65, 95))
    for m in s["mesures"]:
        if rnd.random() < 0.15:
            m["pouls"] = None
    if rnd.random() < 0.2:              # série incomplète
        del s["mesures"][rnd.randint(1, 17):]
    return s


def moy(t):
    s, d, p, n = t
    return {"sys": s, "dia": d, "pouls": p, "n": n, "niveau": T.niveau(s, d), "texte": f"{T.fmt(s)} / {T.fmt(d)}"}


cas = []
debut = dt.date(2024, 1, 3)
completes = []
for i in range(120):
    debut += dt.timedelta(days=rnd.randint(3, 20))
    s = serie_aleatoire(debut)
    mo = T.moyennes(s)
    cas.append({"serie": s, "moyennes": {k: moy(v) for k, v in mo.items()}})
    if T.prochain(s) is None:
        completes.append(s)

st = T.statistiques(completes)


def agr(a):
    return {"n": a["n"], "sys": a["sys"], "dia": a["dia"], "pouls": a["pouls"], "matin": list(a["matin"]),
            "soir": list(a["soir"]), "min": list(a["min"]), "max": list(a["max"])}


evol = []
prec = None
for s, a in st["series"]:
    evol.append(T.fmt(round(a["sys"] - prec["sys"], 1)) if prec else None)
    prec = a
stats = {"global": agr(st["global"]), "au_dessus": st["au_dessus"],
         "an": [[k, n, agr(a)] for k, n, a in st["an"]],
         "mois": [[k[0], k[1], n, agr(a)] for k, n, a in st["mois"]],
         "series": [agr(a) for _, a in st["series"]], "evolution": evol}
json.dump({"cas": cas, "statistiques": stats}, sys.stdout, ensure_ascii=False)
