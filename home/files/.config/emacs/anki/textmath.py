"""textmath.py --- one-line TeX as text for Emacs (used by anki-bridge.py).

Emacs has no formula layout, so a formula is either an image or plain text.
`tex_to_html' turns the common, one-line part of TeX into HTML that shr shows
as real text: Unicode symbols, <i> variables, <sub>/<sup> scripts.  It
returns None for anything it does not know or that needs two dimensions
(environments, \\binom, wide accents …); the caller then uses an image.
"""
import html as _html
import re as _re

NBSP = "\u00a0"
GREEK = dict(alpha="α", beta="β", gamma="γ", delta="δ", epsilon="ϵ", varepsilon="ε", zeta="ζ", eta="η",
             theta="θ", vartheta="ϑ", iota="ι", kappa="κ", lambda_="λ", mu="μ", nu="ν", xi="ξ", pi="π",
             varpi="ϖ", rho="ρ", varrho="ϱ", sigma="σ", varsigma="ς", tau="τ", upsilon="υ", phi="ϕ",
             varphi="φ", chi="χ", psi="ψ", omega="ω", Gamma="Γ", Delta="Δ", Theta="Θ", Lambda="Λ", Xi="Ξ",
             Pi="Π", Sigma="Σ", Upsilon="Υ", Phi="Φ", Psi="Ψ", Omega="Ω")
GREEK["lambda"] = GREEK.pop("lambda_")
RELATIONS = dict(leq="≤", le="≤", geq="≥", ge="≥", neq="≠", ne="≠", approx="≈", sim="∼", simeq="≃",
                 equiv="≡", propto="∝", to="→", rightarrow="→", leftarrow="←", Rightarrow="⇒",
                 Leftarrow="⇐", Leftrightarrow="⇔", iff="⇔", mapsto="↦", Longrightarrow="⟹",
                 Longleftarrow="⟸", longrightarrow="⟶", implies="⟹", leftrightarrow="↔", ll="≪", gg="≫", subset="⊂",
                 subseteq="⊆", supset="⊃", supseteq="⊇", notin="∉", cong="≅", perp="⊥", parallel="∥")
RELATIONS["in"] = "∈"
BINARY = dict(cdot="·", times="×", pm="±", mp="∓", cup="∪", cap="∩", setminus="∖", oplus="⊕", otimes="⊗",
              div="÷", land="∧", lor="∨", wedge="∧", vee="∨", circ="∘", ast="∗", star="⋆")
PLAIN = dict(ldots="…", dots="…", cdots="⋯", vdots="⋮", ddots="⋱", infty="∞", partial="∂", nabla="∇",
             emptyset="∅", varnothing="∅", forall="∀", exists="∃", neg="¬", lnot="¬", bullet="•",
             prime="′", ell="ℓ", hbar="ℏ", langle="⟨", rangle="⟩", lfloor="⌊", rfloor="⌋", lceil="⌈",
             rceil="⌉", lvert="|", rvert="|", vert="|", mid="|", lVert="‖", rVert="‖", Vert="‖",
             backslash="\\", top="⊤", bot="⊥", angle="∠", triangle="△", dagger="†", colon=":",
             lbrace="{", rbrace="}", lbrack="[", rbrack="]", sum="∑", prod="∏", int="∫", oint="∮",
             bigcup="⋃", bigcap="⋂", coprod="∐", Re="ℜ", Im="ℑ", aleph="ℵ", degree="°")
NAMES = ("max min lim sup inf log ln exp sin cos tan cot arg det dim ker gcd deg Pr arcsin arccos arctan "
         "sinh cosh tanh limsup liminf argmax argmin").split()
ACCENTS = dict(tilde="\u0303", widetilde="\u0303", bar="\u0304", overline="\u0304", hat="\u0302",
               widehat="\u0302", dot="\u0307", ddot="\u0308", vec="\u20d7", check="\u030c", breve="\u0306")
SPACES = {",": "\u202f", ":": NBSP, ";": NBSP, "!": "", " ": NBSP, "quad": NBSP * 2, "qquad": NBSP * 4,
          "enspace": NBSP, "thinspace": "\u202f"}
IGNORED = set("left right big Big bigg Bigg bigl bigr Bigl Bigr biggl biggr middle limits nolimits "
              "displaystyle textstyle scriptstyle scriptscriptstyle mathstrut strut".split())
TEXTUAL = set("text textrm mathrm mbox operatorname textnormal textit mathit mathsf mathtt textup".split())
BOLD = set("mathbf boldsymbol bm textbf".split())
BLACKBOARD = dict(R="ℝ", N="ℕ", Z="ℤ", Q="ℚ", C="ℂ", E="𝔼", P="ℙ", F="𝔽", K="𝕂", H="ℍ", I="𝕀")
SCRIPT = {"B": "ℬ", "E": "ℰ", "F": "ℱ", "H": "ℋ", "I": "ℐ", "L": "ℒ", "M": "ℳ", "R": "ℛ"}
TOKEN = _re.compile(r"\\[A-Za-z]+\*?|\\.|[{}_^&~']|\s+|.", _re.S)


class _Unsupported(Exception):
    pass


def _atomic(piece):
    """True if PIECE needs no parentheses in a/b."""
    plain = _html.unescape(_re.sub(r"<[^>]+>", "", piece))
    return bool(_re.fullmatch(r"[\w\u0300-\u036f\u20d7′∞]+|\(.*\)", plain)) and "<sub>" not in piece[:0]


class _Parser:
    def __init__(self, tex):
        self.tokens = TOKEN.findall(tex)
        self.i = 0
        self.script = 0             # inside a sub- or superscript: set tight

    def peek(self):
        while self.i < len(self.tokens) and self.tokens[self.i].isspace():
            self.i += 1
        return self.tokens[self.i] if self.i < len(self.tokens) else None

    def take(self):
        token = self.peek()
        self.i += 1
        return token

    def raw_group(self):
        """The literal text of the next {group}."""
        if self.peek() != "{":
            return self.take() or ""
        self.i += 1
        depth, out = 1, []
        while self.i < len(self.tokens):
            token = self.tokens[self.i]
            self.i += 1
            if token == "{":
                depth += 1
            elif token == "}":
                depth -= 1
                if depth == 0:
                    return "".join(out)
            out.append(token)
        raise _Unsupported("unbalanced")

    def argument(self):
        token = self.peek()
        if token is None:
            raise _Unsupported("missing argument")
        if token == "{":
            self.i += 1
            return self.sequence("}")
        return self.atom(self.take())

    def sequence(self, closing=None):
        out, previous = [], "start"       # previous: start, operand, operator
        while True:
            token = self.peek()
            if token is None:
                if closing:
                    raise _Unsupported("unbalanced")
                break
            if token == "}":
                if not closing:
                    raise _Unsupported("unbalanced")
                self.i += 1
                break
            self.i += 1
            if token in "_^":
                tag = "sub" if token == "_" else "sup"
                self.script += 1
                out.append(f"<{tag}>{self.argument()}</{tag}>")
                self.script -= 1
                continue
            name = token[1:] if token.startswith("\\") else None
            if token in "=<>" or name in RELATIONS:
                symbol = RELATIONS.get(name) or _html.escape(token)
                out.append(symbol if self.script else f"{NBSP}{symbol}{NBSP}")
                previous = "operator"
            elif token in "+-" or name in BINARY:
                symbol = BINARY.get(name) or ("−" if token == "-" else "+")
                out.append(f"{NBSP}{symbol}{NBSP}" if previous == "operand" and not self.script else symbol)
                previous = "operator"
            elif token == ",":
                out.append("," if self.script else "," + "\u202f")
                previous = "operator"
            else:
                piece = self.atom(token)
                out.append(piece)
                if piece.strip(NBSP + "\u202f"):
                    previous = "start" if piece in "([{⟨|" else "operand"
        return "".join(out)

    def atom(self, token):
        if token == "{":
            return self.sequence("}")
        if token == "~":
            return NBSP
        if token == "'":
            return "′"
        if token == "&":
            raise _Unsupported("alignment")
        if not token.startswith("\\"):
            if token.isalpha():
                return f"<i>{token}</i>"
            return _html.escape("∗" if token == "*" else token)
        name = token[1:]
        if name in GREEK:
            return f"<i>{GREEK[name]}</i>" if name[0].islower() else GREEK[name]
        if name in PLAIN:
            return PLAIN[name]
        if name in SPACES:
            return SPACES[name]
        if name in IGNORED:
            if name in ("left", "right", "middle") and self.peek() == ".":
                self.i += 1
            return ""
        if name in NAMES:
            return name + ("\u202f" if self.peek() not in ("_", "^", "(") else "")
        if name.rstrip("*") in TEXTUAL:
            return _html.escape(self.raw_group().replace("~", NBSP)).replace(" ", NBSP)
        if name in BOLD:
            return f"<b>{self.argument()}</b>"
        if name in ("mathbb", "mathcal", "mathscr"):
            letters = self.raw_group().strip()
            table = BLACKBOARD if name == "mathbb" else None
            out = []
            for ch in letters:
                if table is not None:
                    if ch not in table:
                        raise _Unsupported(name)
                    out.append(table[ch])
                elif ch.isupper() and ch.isascii():
                    out.append(SCRIPT.get(ch) or chr(0x1D49C + ord(ch) - ord("A")))
                else:
                    raise _Unsupported(name)
            return "".join(out)
        if name in ACCENTS:
            inner = self.argument()
            plain = _re.sub(r"<[^>]+>", "", inner)
            if len(_html.unescape(plain)) == 1:
                return inner.replace(plain, plain + ACCENTS[name], 1)
            if name == "overline" and "<su" not in inner:
                return _re.sub(r"(?<=>)[^<]+|^[^<]+", lambda m: "".join(c + "\u0305" for c in m.group(0)), inner)
            raise _Unsupported("wide accent")
        if name in ("frac", "tfrac", "dfrac"):
            top, bottom = self.argument(), self.argument()
            wrap = lambda piece: piece if _atomic(piece) else f"({piece})"
            return f"{wrap(top)}/{wrap(bottom)}"
        if name == "sqrt":
            index = ""
            if self.peek() == "[":
                self.i += 1
                parts = []
                while self.peek() not in ("]", None):
                    parts.append(self.atom(self.take()))
                self.i += 1
                index = f"<sup>{''.join(parts)}</sup>"
            inner = self.argument()
            return f"{index}√{inner if _atomic(inner) else '(' + inner + ')'}"
        if len(name) == 1 and not name.isalpha():
            if name == "\\":
                raise _Unsupported("line break")
            return _html.escape({"|": "‖"}.get(name, name))
        raise _Unsupported(name)


def tex_to_html(tex):
    """Return HTML text for TEX, or None if it needs real typesetting."""
    try:
        return '<span class="tm">' + _Parser(_html.unescape(tex)).sequence() + "</span>"
    except _Unsupported:
        return None
