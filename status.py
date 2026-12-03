#!/usr/bin/env python3
"""Status aller Desktop-Chats als gemeinsames JSON für die Chat-Ampel.
Quelle: Sitzungsdateien der Claude-App und Ende des jeweiligen Verlaufs."""
import fcntl
import glob
import json
import os
from pathlib import Path
import sys
import tempfile
import time

APP = os.path.expanduser("~/Library/Application Support/Claude/claude-code-sessions")
PROJ = os.path.expanduser("~/.claude/projects")
FRAGEN = {"AskUserQuestion", "ExitPlanMode"}
AKTIV_MIN = 4  # so lange ohne neue Zeile gilt ein laufender Schritt noch als „arbeitet“
CACHE_ORDNER = Path.home() / "Library/Caches/chat-ampel"
CACHE_SEKUNDEN = 15


def ende(pfad, n=400_000):
    with open(pfad, "rb") as f:
        f.seek(max(0, os.path.getsize(pfad) - n))
        zeilen = f.read().decode("utf-8", "replace").splitlines()[1:]
    out = []
    for z in zeilen:
        try:
            d = json.loads(z)
        except ValueError:
            continue
        if d.get("type") in ("user", "assistant") and not d.get("isSidechain"):
            out.append(d)
    return out


def bloecke(d):
    c = (d.get("message") or {}).get("content")
    if isinstance(c, str):
        return [{"type": "text", "text": c}]
    return [x for x in c or [] if isinstance(x, dict)]


def lage(eintraege, alter_min):
    """-> (status, hinweis)"""
    if not eintraege:
        return "still", ""
    offen, letzte_frage, letzter_text, wrap = {}, "", "", None
    for d in eintraege:
        for b in bloecke(d):
            t = b.get("type")
            if t == "tool_use":
                offen[b.get("id")] = b
                if b.get("name", "").endswith("wrap_up"):
                    wrap = b.get("input") or {}
            elif t == "tool_result":
                offen.pop(b.get("tool_use_id"), None)
            elif t == "text" and d["type"] == "assistant":
                letzter_text = b.get("text", "")
            elif t == "text" and d["type"] == "user" and not b.get("text", "").lstrip().startswith("<"):
                wrap, letzter_text = None, ""  # neue Nachricht des Nutzers: alter Abschluss zählt nicht mehr
    for b in offen.values():
        if b.get("name") in FRAGEN:
            fr = (b.get("input") or {}).get("questions") or [{}]
            return "wartet", fr[0].get("question", "Frage offen")
    letzt = eintraege[-1]
    fertig = letzt["type"] == "assistant" and (letzt.get("message") or {}).get("stop_reason") == "end_turn"
    if not fertig:
        if alter_min < AKTIV_MIN:
            return "arbeitet", ""
        return "still", f"seit {int(alter_min)} min nichts Neues (Freigabe offen oder abgebrochen?)"
    if wrap and (wrap.get("blocked") or wrap.get("ask")):
        return "wartet", wrap.get("ask") or "wartet auf deine Antwort"
    if letzter_text.rstrip().endswith("?"):
        return "wartet", letzter_text.strip().splitlines()[-1][:160]
    return "fertig", (wrap or {}).get("recap", "")[:160]


def status_sammeln():
    jetzt, liste = time.time(), []
    for f in glob.glob(glob.escape(APP) + "/*/*/local_*.json"):
        try:
            s = json.load(open(f))
        except (OSError, ValueError):
            continue
        if s.get("isArchived"):
            continue
        v = glob.glob(glob.escape(PROJ) + f"/*/{s.get('cliSessionId')}.jsonl")
        mt = os.path.getmtime(v[0]) if v else (s.get("lastActivityAt") or 0) / 1000
        if jetzt - mt > 14 * 86400:  # shortcut: älter als 14 Tage wird nicht gelesen
            continue
        alter = (jetzt - mt) / 60
        st, hinweis = lage(ende(v[0]), alter) if v else ("still", "")
        if s.get("interruptedAwaitingPerson"):
            st = "wartet"
        liste.append({"id": s["sessionId"], "cli": s.get("cliSessionId") or "", "titel": s.get("title") or "Ohne Titel", "status": st,
                      "hinweis": " ".join(hinweis.split()), "alterMin": int(alter)})
    liste.sort(key=lambda x: x["alterMin"])
    # wartende Chats immer zeigen, egal wie alt; der Rest: letzte 72 h, höchstens 30
    for c in liste:
        if c["status"] == "wartet" and c["alterMin"] > 72 * 60:
            c["status"] = "alt"
    rest = [c for c in liste if c["status"] != "wartet" and c["alterMin"] <= 72 * 60][:30]
    return [c for c in liste if c["status"] in ("wartet", "alt")] + rest


def frischer_stand(pfad):
    try:
        with pfad.open("rb") as datei:
            alter = time.time() - os.fstat(datei.fileno()).st_mtime
            if 0 <= alter < CACHE_SEKUNDEN:
                return datei.read()
    except FileNotFoundError:
        pass
    return None


def gemeinsamer_stand():
    CACHE_ORDNER.mkdir(mode=0o700, parents=True, exist_ok=True)
    stand = CACHE_ORDNER / "status.json"
    daten = frischer_stand(stand)
    if daten is not None:
        return daten

    with (CACHE_ORDNER / "status.lock").open("ab") as sperre:
        fcntl.flock(sperre, fcntl.LOCK_EX)
        # Nach dem Warten kann eine andere Sitzung den Stand schon erneuert haben.
        daten = frischer_stand(stand)
        if daten is not None:
            return daten

        daten = json.dumps(status_sammeln(), ensure_ascii=False).encode("utf-8")
        with tempfile.NamedTemporaryFile(dir=CACHE_ORDNER, delete=False) as datei:
            temp = Path(datei.name)
            try:
                datei.write(daten)
                datei.close()
                temp.replace(stand)
            finally:
                temp.unlink(missing_ok=True)
        return daten


if __name__ == "__main__":
    sys.stdout.buffer.write(gemeinsamer_stand())
