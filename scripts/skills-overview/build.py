#!/usr/bin/env python3
"""Builds a browsable overview of the MCP skills in src/Gainer.Api/Mcp/Skills.

Writes two files into <temp dir>/gainer-skills-overview (printed at the end):
  index.html           the overview page (skill map, line counts, frontmatter, structure)
  skills-content.json  the full Markdown of every skill file, loaded by the page's viewer

Publish both together, e.g. as a Claude Artifact with skills-content.json as a supporting
file, or look at them locally (fetch() does not work from file://):
  python3 -I scripts/skills-overview/build.py --base origin/main
  python3 -m http.server 8000 --bind 0.0.0.0 -d /tmp/gainer-skills-overview

"new" and "changed" compare against --base (default: main), a branch, tag or commit name.
"""

import argparse
import json
import re
import subprocess
import tempfile
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = Path(tempfile.gettempdir()) / "gainer-skills-overview"
# A ref name for git: letters, digits and . _ / - only, not starting with "-" (so it cannot be read as an option).
REF = re.compile(r"\w[\w./-]{0,199}", re.ASCII)

GROUP = {
    "fitness-data-principles": "basis",
    "training-program-design": "training",
    "training-progression-recovery": "training",
    "training-plan-builder": "training",
    "nutrition-energy-macros": "food",
    "protein-quality-and-diets": "food",
    "supplement-evidence": "food",
    "salt-and-hydration": "food",
    "personal-goal": "goal",
}

# Short German summary per skill, shown as "Wofür". Skills without an entry show none.
PURPOSE = {
    "fitness-data-principles": "Grundregeln für jede Antwort aus Gainer-Daten: welches Tool welche Frage beantwortet, Zahlen richtig lesen, vorsichtig beraten, Schreiben nur mit Bestätigung, das Nutzer-Gedächtnis pflegen und für Fachfragen den passenden Themen-Skill lesen.",
    "training-program-design": "Wie ein Krafttrainingsplan aufgebaut ist und wie man einen bestehenden Plan beurteilt: Split für 2–6 Trainingstage, Frequenz pro Muskel, Sätze pro Woche, Last- und Wiederholungsbereiche, RIR, Pausen, Übungsauswahl, Anpassungen für Frauen und Ältere.",
    "training-progression-recovery": "Fortschritt und Erholung über Wochen: doppelte Progression mit RIR-Ziel, Plateaus, Periodisierung, Deloads, Schlaf und Stress, Wiedereinstieg nach einer Pause, Kraft plus Ausdauer oder Sport, Rekomposition.",
    "training-plan-builder": "Baut über ein kurzes Aufnahmegespräch einen persönlichen Plan in Gainer: erst Gedächtnis und Daten lesen, dann nur nach dem Rest fragen (neun Blöcke von Gesundheitscheck bis Ernährung, höchstens 2–3 Fragen pro Runde), Workouts, Übungen, Sätze und Rhythmus vorschlagen und erst nach Zustimmung speichern. Bei Warnzeichen abbrechen und verweisen.",
    "nutrition-energy-macros": "Wie viel essen: Kalorienbedarf schätzen und über geloggte Zufuhr plus Gewichtstrend korrigieren, Defizit oder Überschuss und Tempo, Mengen für Protein, Kohlenhydrate, Fett und Ballaststoffe, Alkohol, Timing, Durchhalten. Gainers Kalorienrechner hat Vorrang; bei Warnzeichen gibt der Skill keine Zahlen.",
    "protein-quality-and-diets": "Ob eine Proteinquelle oder Mahlzeit gut genug ist: essentielle Aminosäuren, DIAAS und PDCAAS, Leucin pro Mahlzeit, Pflanzenprotein kombinieren, Kollagen, BCAA/EAA, Etiketten lesen, kritische Nährstoffe bei veganer, vegetarischer, ketogener und proteinreicher Kost sowie im Alter.",
    "supplement-evidence": "Ob ein Supplement wirkt, sich lohnt, sicher ist und wie man es dosiert: Bewertungsskala, EU-Health-Claims gegen Marketing, Verunreinigung und Doping, Wechselwirkungen. Deckt Kreatin (auch als Gummies), Koffein, Beta-Alanin, Omega-3, D3/K2, Magnesium, Zink, Eisen, B-Vitamine, Kollagen, Probiotika, Melatonin, Ashwagandha und mehr ab.",
    "salt-and-hydration": "Salz, Elektrolyte und Trinken: zu viel und zu wenig Natrium, Blutdruck, Jodsalz, Kalium-Ersatzsalz, Schweißverluste und wann extra Natrium hilft, Elektrolytprodukte, Trinkmenge im Alltag und beim Training, Hyponatriämie, und warum Salz, Wasser und Kohlenhydrate die Waage springen lassen.",
    "personal-goal": "Legt mit dem Nutzer ein realistisches Ziel fest: Ergebnis- und Prozessziele, evidenzbasiertes Tempo, Zieldatum als Spanne. Zeigt den Weg als Diagramm oder Tabelle und richtet erst nach Zustimmung Gainer ein (Körperziel, Ernährungsziele, Trainingsplan, Rhythmus). Grundlage sind vier Ebenen: eigenes Warum, ein bis zwei Verhaltensziele, Wenn-dann-Plan mit Plan B, Monitoring alle 4–6 Wochen.",
}


def run_git(repo, *args, check=False):
    result = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True, check=check)
    return result.stdout if result.returncode == 0 else None


def checked_ref(value):
    if not REF.fullmatch(value) or ".." in value:
        raise argparse.ArgumentTypeError(f"not a plain branch, tag or commit name: {value!r}")
    return value


def headings(text):
    out, fence = [], False
    for line in text.splitlines():
        if line.startswith("```"):
            fence = not fence
        if not fence and re.match(r"^#{1,3} ", line):
            out.append(line.rstrip())
    return out


def description(text):
    match = re.match(r"^---\n(.*?)\n---\n", text, re.DOTALL)
    if not match:
        return None, False
    for line in match.group(1).splitlines():
        if line.startswith("description:"):
            raw = line[len("description:") :].strip()
            quoted = raw.startswith('"') and raw.endswith('"')
            return (json.loads(raw) if quoted else raw), quoted
    return None, False


def references(folder, content):
    refs: list[dict] = []
    ref_dir = folder / "references"
    if not ref_dir.exists():
        return refs
    for ref in sorted(ref_dir.glob("*.md")):
        ref_text = ref.read_text(encoding="utf-8")
        content[f"{folder.name}/references/{ref.name}"] = ref_text
        refs.append({"f": ref.name, "n": len(ref_text.splitlines()), "h": headings(ref_text)})
    refs.sort(key=lambda r: -r["n"])
    return refs


def change_state(repo, rel_dir, base, base_skill):
    """Returns (change, commit): new, changed or unchanged against base, and where the latest state lives."""
    porcelain = (run_git(repo, "status", "--porcelain", "--", rel_dir) or "").strip()
    differs = bool((run_git(repo, "diff", "--name-only", "--end-of-options", base, "--", rel_dir) or "").strip())
    if base_skill is None:
        change = "neu"
    elif differs or porcelain:
        change = "geändert"
    else:
        change = "unverändert"
    if porcelain:
        return change, "nicht committet"
    last = (run_git(repo, "log", "-1", "--format=%h", "--end-of-options", f"{base}..HEAD", "--", rel_dir) or "").strip()
    if last:
        return change, f"committet in {last}"
    return change, f"auf {base}"


def not_for(desc, skills_dir, name):
    if not desc or "Not for" not in desc:
        return []
    tail = desc[desc.index("Not for") :]
    return [p.name for p in skills_dir.iterdir() if p.is_dir() and p.name != name and p.name in tail]


def skill_entry(repo, skills_dir, folder, base, content):
    rel_dir = folder.relative_to(repo).as_posix()
    skill_md = folder / "SKILL.md"
    text = skill_md.read_text(encoding="utf-8") if skill_md.exists() else ""
    if text:
        content[f"{folder.name}/SKILL.md"] = text
    desc, quoted = description(text)
    base_skill = run_git(repo, "show", "--end-of-options", f"{base}:{rel_dir}/SKILL.md")
    base_heads = set(headings(base_skill)) if base_skill else set()
    heads = [{"t": h, "new": bool(base_skill) and h not in base_heads} for h in headings(text)]
    change, commit = change_state(repo, rel_dir, base, base_skill)
    return {
        "id": folder.name,
        "group": GROUP.get(folder.name, "other"),
        "purpose": PURPOSE.get(folder.name, ""),
        "desc": desc,
        "quoted": quoted,
        "skill": len(text.splitlines()),
        "heads": heads,
        "refs": references(folder, content),
        "change": change,
        "commit": commit,
        "notFor": not_for(desc, skills_dir, folder.name),
    }


def collect(repo, skills_dir, base):
    content: dict[str, str] = {}
    skills = [
        skill_entry(repo, skills_dir, folder, base, content)
        for folder in sorted(p for p in skills_dir.iterdir() if p.is_dir())
    ]
    return skills, content


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument(
        "--base", default="main", type=checked_ref, help="branch, tag or commit to compare against (default: main)"
    )
    args = parser.parse_args()

    repo = Path(run_git(HERE, "rev-parse", "--show-toplevel", check=True).strip())
    skills, content = collect(repo, repo / "src/Gainer.Api/Mcp/Skills", args.base)
    meta = {
        "date": datetime.now().astimezone().strftime("%d.%m.%Y"),
        "branch": (run_git(repo, "rev-parse", "--abbrev-ref", "HEAD") or "").strip(),
        "head": (run_git(repo, "rev-parse", "--short", "HEAD") or "").strip(),
        "base": args.base,
        "dirty": any(s["commit"] == "nicht committet" for s in skills),
    }

    OUT.mkdir(parents=True, exist_ok=True)
    payload = json.dumps({"skills": skills, "meta": meta}, ensure_ascii=False).replace("</", "<\\/")
    page = (HERE / "template.html").read_text(encoding="utf-8").replace("/*__DATA__*/null", payload)
    (OUT / "index.html").write_text(page, encoding="utf-8")
    (OUT / "skills-content.json").write_text(json.dumps(content, ensure_ascii=False), encoding="utf-8")
    lines = sum(s["skill"] + sum(r["n"] for r in s["refs"]) for s in skills)
    print(f"{len(skills)} skills, {len(content)} files, {lines} lines -> {OUT}")


if __name__ == "__main__":
    main()
