"""anki-bridge.py --- headless bridge between Emacs and the local Anki collection.

Speaks JSON lines on stdin/stdout: one request object per line, one reply per
line ({"ok": true, ...} or {"ok": false, "error": "..."}).  It uses Anki's own
Python library, so scheduling, undo and sync behave exactly like the desktop
app, which must not be running at the same time.  The collection is opened
lazily and, after IDLE seconds without a request, synced and closed again, so
the desktop app or other scripts can use it in between.

Run with the Python bundled in Guix's anki-bin (see anki-conf.el).
"""
import hashlib, html, importlib.util, io, json, os, pickle, re, select, sqlite3, subprocess, sys, tempfile, time

# textmath.py lies next to this script; the script itself may be a symlink
# into the store, so resolve the neighbour from the path it was called by.
_spec = importlib.util.spec_from_file_location(
    "textmath", os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), "textmath.py"))
textmath = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(textmath)

BASE = os.path.expanduser(os.environ.get("ANKI_BASE", "~/.local/share/Anki2"))
OVERRIDE = os.environ.get("ANKI_COLLECTION")          # a copy, for tests: no sync
CACHE = os.path.expanduser(os.environ.get("ANKI_MATH_CACHE", "~/.cache/anki-emacs/math"))
IDLE = 600

col = None
current = None        # (Card, states) of the card being shown


class Unp(pickle.Unpickler):
    """Read Anki's pickled profile without importing Qt classes."""
    def find_class(self, module, name):
        try:
            return super().find_class(module, name)
        except Exception:
            return lambda *a, **k: None


def profile():
    db = sqlite3.connect("file:" + os.path.join(BASE, "prefs21.db") + "?mode=ro", uri=True)
    rows = [(n, d) for n, d in db.execute("select name, data from profiles") if n != "_global"]
    want = os.environ.get("ANKI_PROFILE")
    name, data = next((r for r in rows if r[0] == want), rows[0])
    return name, Unp(io.BytesIO(data)).load()


def desktop_running():
    for pid in os.listdir("/proc"):
        if pid.isdigit():
            try:
                with open(f"/proc/{pid}/cmdline", "rb") as f:
                    if b".anki-real" in f.read().split(b"\0")[0]:
                        return True
            except OSError:
                pass
    return False


def collection():
    global col
    if col is None:
        if desktop_running():
            raise RuntimeError("Anki desktop is running; close it first")
        from anki.collection import Collection
        path = OVERRIDE or os.path.join(BASE, profile()[0], "collection.anki2")
        col = Collection(path)
    return col


def close():
    global col, current
    if col is not None:
        col.close()
    col, current = None, None


# ── rendering ────────────────────────────────────────────────────────────────
MATH = re.compile(r"\\\((.+?)\\\)|\\\[(.+?)\\\]", re.S)


MARGIN, INSET_TOP, INSET_BOTTOM, CAP_HEIGHT = 1.5, 0.2, 0.4, 0.683   # pt, em, em, em (New Computer Modern)


def ascent(size):
    """Percentage of an inline formula image that lies above the baseline."""
    above = MARGIN + (INSET_TOP + CAP_HEIGHT) * size
    return round(100 * above / (above + MARGIN + INSET_BOTTOM * size))


class Interrupted(Exception):
    """A request arrived while formulas were being set ahead of time."""


prefetching = False


def run_typst(command):
    """Run Typst; True on success.  While prefetching, give way to Emacs:
if a request arrives, stop Typst and raise Interrupted."""
    if not prefetching:
        return subprocess.run(command, capture_output=True).returncode == 0
    process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    while process.poll() is None:
        if select.select([sys.stdin], [], [], 0.02)[0]:
            process.kill()
            process.wait()
            raise Interrupted()
    return process.returncode == 0


def typst_compile(items, color, size):
    """Compile (path, tex, display) ITEMS in one Typst run; True on success."""
    with tempfile.TemporaryDirectory() as tmp:
        doc = ['#import "@preview/mitex:0.2.5": mi, mitex',
               f'#set page(width: auto, height: auto, margin: {MARGIN}pt, fill: none)',
               f'#set text(size: {size}pt, fill: rgb("{color}"))']
        for i, (p, tex, display) in enumerate(items):
            body = json.dumps(html.unescape(tex).replace("\n", " "), ensure_ascii=False)
            # Inline formulas get room above and below: the page is cut to the
            # text line (cap height to baseline), which would clip subscripts
            # and accents.  INSET_TOP/INSET_BOTTOM are in em; see ascent().
            doc.append(("#pagebreak()\n" if i else "")
                       + (f"#mitex({body})" if display
                          else f"#box(inset: (top: {INSET_TOP}em, bottom: {INSET_BOTTOM}em), mi({body}))"))
        src = os.path.join(tmp, "m.typ")
        with open(src, "w") as f:
            f.write("\n".join(doc))
        if not run_typst(["typst", "compile", src, os.path.join(tmp, "m-{p}.svg")]):
            return False
        for i, (p, _, _) in enumerate(items):
            os.replace(os.path.join(tmp, "m.svg" if len(items) == 1 and not os.path.exists(os.path.join(tmp, "m-1.svg")) else f"m-{i + 1}.svg"), p)
    return True


def typst_math(snippets, color, size):
    """Render TeX SNIPPETS to SVG files through Typst + mitex.
Return one path per snippet, or None where a formula does not compile."""
    os.makedirs(CACHE, exist_ok=True)
    paths, todo = [], []
    for tex, display in snippets:
        key = hashlib.sha1(f"3|{tex}|{display}|{color}|{size}".encode()).hexdigest()[:20]
        p = os.path.join(CACHE, key + ".svg")
        paths.append(p)
        if not os.path.exists(p) and not any(x[0] == p for x in todo):
            todo.append((p, tex, display))
    if todo and not typst_compile(todo, color, size):
        for item in todo:                       # isolate the formula that fails
            typst_compile([item], color, size)
    return [p if os.path.exists(p) else None for p in paths]


def render(text, color, size, media, mode="mixed"):
    """Prepare card HTML for Emacs: local image paths and formulas.
MODE decides how formulas appear: "image" sets all of them with Typst;
"mixed" writes inline formulas as text and sets display formulas; "text"
writes every formula as text.  A formula that cannot be written as one line
of text is always set as an image."""
    text = re.sub(r"\[sound:[^\]]+\]", "", text)
    text = re.sub(r'(<img[^>]+src=")(?!https?:|file:|data:)([^"]+)"',
                  lambda m: m.group(1) + "file://" + os.path.join(media, html.unescape(m.group(2))) + '"', text)
    plan, images = [], []            # per formula: text HTML, or None for an image
    for m in MATH.finditer(text):
        display = m.group(2) is not None
        as_text = None
        if mode == "text" or (mode == "mixed" and not display):
            as_text = textmath.tex_to_html(m.group(1) or m.group(2))
            if as_text is not None:     # spaces Emacs must not break at; see anki-conf.el
                as_text = as_text.replace("\u00a0", "\ue000").replace("\u202f", "\ue001")
        plan.append(as_text)
        if as_text is None:
            images.append((m.group(1) or m.group(2), display))
    if not plan:
        return text
    paths = iter(typst_math(images, color, size) if images else [])
    steps = iter(plan)

    def sub(m):
        display = m.group(2) is not None
        as_text = next(steps)
        if as_text is not None:
            return f'<p class="math">{as_text}</p>' if display else as_text
        p = next(paths)
        if p is None:
            return m.group(0)
        if display:
            return f'<p class="math"><img src="file://{p}" alt="formula" class="math"></p>'
        return f'<img src="file://{p}" alt="formula" class="math" data-ascent="{ascent(float(size))}">'
    return MATH.sub(sub, text)


def prefetch(req):
    """Set the formulas of the cards that come next, while the user reads.
Gives way as soon as Emacs sends another request."""
    global prefetching
    if col is None:
        return
    from anki.cards import Card
    media = col.media.dir()
    prefetching = True
    try:
        for item in col.sched.get_queued_cards(fetch_limit=6).cards[1:]:
            if select.select([sys.stdin], [], [], 0)[0]:
                return
            card = Card(col, backend_card=item.card)
            for text in (card.question(), card.answer()):
                render(text, req.get("color", "#000000"), req.get("size", 12), media, req.get("math", "mixed"))
    except Interrupted:
        pass
    finally:
        prefetching = False


# ── commands ─────────────────────────────────────────────────────────────────
def tree(node, out):
    for c in node.children:
        out.append({"id": c.deck_id, "name": c.name, "level": c.level, "new": c.new_count,
                    "learn": c.learn_count, "review": c.review_count})
        tree(c, out)
    return out


def cmd_decks(req):
    c = collection()
    return {"decks": tree(c.sched.deck_due_tree(), [])}


def cmd_next(req):
    global current
    c = collection()                    # imports anki.collection first; anki.cards alone is circular
    from anki.cards import Card
    if req.get("deck"):
        c.decks.set_current(int(req["deck"]))
    q = c.sched.get_queued_cards()
    counts = {"new": q.new_count, "learn": q.learning_count, "review": q.review_count}
    if not q.cards:
        current = None
        return {"done": True, "counts": counts, "deck": c.decks.name(c.decks.get_current_id())}
    top = q.cards[0]
    card = Card(c, backend_card=top.card)
    card.start_timer()
    current = (card, top.states)
    media = c.media.dir()
    color, size = req.get("color", "#000000"), req.get("size", 12)
    return {"card": card.id, "note": card.nid, "deck": c.decks.name(card.did), "counts": counts,
            "queue": int(top.queue),
            "question": render(card.question(), color, size, media, req.get("math", "mixed")),
            "answer": render(card.answer(), color, size, media, req.get("math", "mixed")),
            "buttons": list(c.sched.describe_next_states(top.states))}


def cmd_answer(req):
    global current
    c = collection()
    from anki.scheduler.v3 import CardAnswer
    if current is None or current[0].id != int(req["card"]):
        raise RuntimeError("card is no longer current; refresh")
    card, states = current
    rating = {1: CardAnswer.AGAIN, 2: CardAnswer.HARD, 3: CardAnswer.GOOD, 4: CardAnswer.EASY}[int(req["ease"])]
    c.sched.answer_card(c.sched.build_answer(card=card, states=states, rating=rating))
    current = None
    return {}


def cmd_undo(req):
    global current
    c = collection()
    current = None
    try:
        out = c.undo()
        return {"undone": out.operation}
    except Exception as e:
        raise RuntimeError("nothing to undo" if "UndoEmpty" in type(e).__name__ else str(e))


def cmd_card_action(req):
    global current
    c = collection()
    cid = int(req["card"])
    if req["action"] == "bury":
        c.sched.bury_cards([cid])
    elif req["action"] == "suspend":
        c.sched.suspend_cards([cid])
    else:
        raise RuntimeError("unknown action")
    current = None
    return {}


def cmd_flag(req):
    """Set or clear (0) the flag of a card; the card stays current."""
    c = collection()
    flag = int(req["flag"])
    if not 0 <= flag <= 7:
        raise RuntimeError("flag out of range")
    c.set_user_flag_for_cards(flag, [int(req["card"])])
    return {"flag": flag}


def note_dict(c, note):
    cards = note.cards()
    return {"note": note.id, "model": note.note_type()["name"], "tags": note.tags,
            "deck": c.decks.name(cards[0].did) if cards else "",
            "fields": [[k, v] for k, v in note.items()]}


def cmd_note(req):
    c = collection()
    return note_dict(c, c.get_note(int(req["note"])))


def cmd_update_note(req):
    c = collection()
    note = c.get_note(int(req["note"]))
    for k, v in req["fields"]:
        note[k] = v
    if "tags" in req:
        note.tags = req["tags"]
    c.update_note(note)
    return {}


def cmd_models(req):
    c = collection()
    return {"models": [{"name": m["name"], "fields": [f["name"] for f in m["flds"]]} for m in c.models.all()],
            "decks": [d.name for d in c.decks.all_names_and_ids() if not c.decks.get(d.id).get("dyn")]}


def cmd_add_note(req):
    c = collection()
    m = c.models.by_name(req["model"])
    if m is None:
        raise RuntimeError("unknown note type " + req["model"])
    note = c.new_note(m)
    for k, v in req["fields"]:
        note[k] = v
    note.tags = req.get("tags", [])
    if not note.fields[0].strip():
        raise RuntimeError("first field is empty")
    c.add_note(note, c.decks.id(req["deck"]))
    return {"note": note.id}


def cmd_search(req):
    c = collection()
    ids = c.find_notes(req["query"])[: int(req.get("limit", 200))]
    out = []
    for nid in ids:
        n = c.get_note(nid)
        first = re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", n.fields[0]))).strip()
        out.append({"note": nid, "model": n.note_type()["name"], "first": first[:120]})
    return {"notes": out, "total": len(c.find_notes(req["query"]))}


def cmd_sync(req):
    if OVERRIDE:
        time.sleep(float(os.environ.get("ANKI_TEST_SYNC_SECONDS", 0)))   # lets tests see a slow sync
        return {"message": "test collection, no sync"}
    c = collection()
    from anki.sync import SyncAuth
    _, prof = profile()
    if not prof.get("syncKey"):
        raise RuntimeError("no AnkiWeb login stored; log in once with Anki desktop")
    auth = SyncAuth(hkey=prof["syncKey"], endpoint=prof.get("currentSyncUrl") or "https://sync16.ankiweb.net/")
    r = c.sync_collection(auth, False)
    if r.required:
        raise RuntimeError("AnkiWeb asks for a full one-way sync; do that once in Anki desktop")
    msg = "collection synced"
    if req.get("media", True):
        c.sync_media(auth)
        time.sleep(0.5)
        while c.media_sync_status().active:
            time.sleep(0.5)
        msg += ", media synced"
    return {"message": msg}


def cmd_close(req):
    close()
    return {}


COMMANDS = {n[4:]: f for n, f in globals().items() if n.startswith("cmd_")}


def main():
    out = sys.stdout
    while True:
        ready, _, _ = select.select([sys.stdin], [], [], IDLE)
        if not ready:
            # Idle: bring answers to AnkiWeb before letting go of the
            # collection, in case the session is never quit properly.
            if col is not None and not OVERRIDE:
                try:
                    cmd_sync({"media": False})
                except Exception:
                    pass
            close()
            continue
        line = sys.stdin.readline()
        if not line:
            break
        try:
            req = json.loads(line)
            reply = COMMANDS[req["cmd"]](req)
            reply["ok"] = True
        except Exception as e:      # report every failure to Emacs, keep serving
            reply = {"ok": False, "error": f"{e}" or type(e).__name__}
        out.write(json.dumps(reply, ensure_ascii=False) + "\n")
        out.flush()
        if reply.get("ok") and reply.get("card") and req.get("cmd") == "next":
            try:
                prefetch(req)
            except Exception:       # warming the cache must never break a session
                pass
    close()


if __name__ == "__main__":
    main()
