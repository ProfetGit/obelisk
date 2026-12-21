"""Turns an answer into text that reads well aloud: numbers, money, units, dates, times, versions, links.

The speech engine reads digits clumsily ("1,234" as one-two-three-four, "6.12.1" as a date, "10%" oddly),
so everything numeric is spelled out in words first.
"""
import re

ONES = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
TENS = "_ _ twenty thirty forty fifty sixty seventy eighty ninety".split()
SCALES = [(10**12, "trillion"), (10**9, "billion"), (10**6, "million"), (10**3, "thousand")]
MONTHS = "January February March April May June July August September October November December".split()
ORD_IRREG = {"one": "first", "two": "second", "three": "third", "five": "fifth", "eight": "eighth", "nine": "ninth", "twelve": "twelfth"}


def below_thousand(n):
    out = []
    if n >= 100:
        out.append(ONES[n // 100] + " hundred")
        n %= 100
    if n >= 20:
        out.append(TENS[n // 10] + ("-" + ONES[n % 10] if n % 10 else ""))
    elif n or not out:
        out.append(ONES[n])
    return " ".join(x for x in out if x)


def words(n):
    n = int(n)
    if n < 0:
        return "minus " + words(-n)
    if n < 1000:
        return below_thousand(n)
    parts = []
    for size, name in SCALES:
        if n >= size:
            parts.append(below_thousand(n // size) if n // size < 1000 else words(n // size))
            parts[-1] += " " + name
            n %= size
    if n:
        parts.append(below_thousand(n))
    return " ".join(parts)


def digits(s):
    return " ".join(ONES[int(c)] for c in s if c.isdigit())


def year(n):
    """1100-2099 the way people say years."""
    if 2000 <= n <= 2009:
        return "two thousand" + (" " + ONES[n - 2000] if n > 2000 else "")
    hi, lo = divmod(n, 100)
    if lo == 0:
        return words(hi) + " hundred"
    return words(hi) + (" oh " + ONES[lo] if lo < 10 else " " + words(lo))


def ordinal(n):
    w = words(n)
    head, sep, last = w.rpartition(" ")
    if "-" in last:
        a, _, b = last.partition("-")
        last = a + "-" + ordword(b)
    else:
        last = ordword(last)
    return head + sep + last


def ordword(w):
    if w in ORD_IRREG:
        return ORD_IRREG[w]
    if w.endswith("y"):
        return w[:-1] + "ieth"
    return w + "th"


def decimal(whole, frac):
    return words(int(whole.replace(",", "") or 0)) + " point " + digits(frac)


UNITS = {
    "kb": "kilobytes", "mb": "megabytes", "gb": "gigabytes", "tb": "terabytes", "kib": "kibibytes", "mib": "mebibytes", "gib": "gibibytes",
    "khz": "kilohertz", "mhz": "megahertz", "ghz": "gigahertz", "hz": "hertz", "w": "watts", "kw": "kilowatts", "v": "volts", "mv": "millivolts",
    "ms": "milliseconds", "s": "seconds", "sec": "seconds", "min": "minutes", "h": "hours", "hr": "hours", "hrs": "hours",
    "km": "kilometers", "m": "meters", "cm": "centimeters", "mm": "millimeters", "kg": "kilograms", "g": "grams", "mg": "milligrams",
    "l": "liters", "ml": "milliliters", "fps": "frames per second", "px": "pixels", "rpm": "r p m", "mbps": "megabits per second",
    "gbps": "gigabits per second", "kbps": "kilobits per second", "km/h": "kilometers per hour", "mph": "miles per hour", "kwh": "kilowatt hours",
    "mah": "milliamp hours", "dpi": "d p i", "ppi": "p p i",
}
NUM = r"\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:\.\d+)?"
UNIT_RE = "|".join(sorted((re.escape(u) for u in UNITS), key=len, reverse=True))
CURRENCY = {"$": ("dollar", "dollars", "cent", "cents"), "€": ("euro", "euros", "cent", "cents"), "£": ("pound", "pounds", "penny", "pence")}


def plural(n, one, many):
    return one if n == 1 else many


def money(sym, amount):
    one, many, c1, cm = CURRENCY[sym]
    amount = amount.replace(",", "").replace(" ", "")
    whole, _, frac = amount.partition(".")
    w = int(whole or 0)
    out = words(w) + " " + plural(w, one, many)
    if frac and int(frac[:2].ljust(2, "0")):
        c = int(frac[:2].ljust(2, "0"))
        out += " and " + words(c) + " " + plural(c, c1, cm)
    return out


def number_token(tok):
    t = tok.replace(",", "")
    if len(t) > 1 and t[0] == "0" and "." not in t or len(t) > 9 and "." not in t:
        return digits(t)
    if "." in t:
        whole, frac = t.split(".", 1)
        return decimal(whole, frac)
    if len(t) > 12:
        return digits(t)
    return words(t)


def spoken(text):
    t = str(text)
    t = re.sub(r"```.*?```", " (code) ", t, flags=re.S)
    t = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", t)
    t = re.sub(r"https?://(?:www\.)?([^\s/)]+)[^\s)]*", lambda m: m.group(1).replace(".", " dot "), t)
    t = re.sub(r"`([^`]*)`", r"\1", t)
    t = re.sub(r"[☀-➿\U0001f300-\U0001faff️]", "", t)

    # dates and times first, before the digits get split
    t = re.sub(r"\b(\d{4})-(\d{2})-(\d{2})\b", lambda m: "%s %s, %s" % (MONTHS[int(m.group(2)) - 1] if 1 <= int(m.group(2)) <= 12 else m.group(2), ordinal(int(m.group(3))), year(int(m.group(1)))), t)
    t = re.sub(r"\b(\d{1,2})\.(\d{1,2})\.(\d{4})\b", lambda m: "%s %s, %s" % (MONTHS[int(m.group(2)) - 1] if 1 <= int(m.group(2)) <= 12 else m.group(2), ordinal(int(m.group(1))), year(int(m.group(3)))), t)

    def clock(m):
        h, mi = int(m.group(1)), int(m.group(2))
        suffix = (m.group(3) or "").replace(".", "").lower()
        if suffix in ("am", "pm"):
            return "%s%s %s" % (words(h), "" if mi == 0 else (" oh " + ONES[mi] if mi < 10 else " " + words(mi)), " ".join(suffix))
        if mi == 0:
            return words(h) + (" o'clock" if h not in (0,) else " hundred hours")
        return words(h) + (" oh " + ONES[mi] if mi < 10 else " " + words(mi))
    t = re.sub(r"\b([01]?\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?\s*([ap]\.?m\.?)?(?![\d:])", clock, t, flags=re.I)

    # money, percent, degrees, units
    t = re.sub(r"([$€£])\s?(" + NUM + r")(?:(k|m|bn|b)\b)?", lambda m: (money(m.group(1), m.group(2)) if not m.group(3) else
               number_token(m.group(2)) + " " + {"k": "thousand", "m": "million", "bn": "billion", "b": "billion"}[m.group(3).lower()] + " " + CURRENCY[m.group(1)][1]), t, flags=re.I)
    t = re.sub(r"(" + NUM + r")\s?(€|EUR\b)", lambda m: money("€", m.group(1)), t)
    t = re.sub(r"(" + NUM + r")\s?%", lambda m: number_token(m.group(1)) + " percent", t)
    t = re.sub(r"(-?(?:" + NUM + r"))\s?°\s?([CFK])\b", lambda m: ("minus " if m.group(1).startswith("-") else "") + number_token(m.group(1).lstrip("-")) + " degrees " + {"C": "Celsius", "F": "Fahrenheit", "K": "Kelvin"}[m.group(2)], t)
    t = re.sub(r"(-?(?:" + NUM + r"))\s?°", lambda m: ("minus " if m.group(1).startswith("-") else "") + number_token(m.group(1).lstrip("-")) + " degrees", t)
    t = re.sub(r"(" + NUM + r")\s?(%s)\b" % UNIT_RE, lambda m: number_token(m.group(1)) + " " + UNITS[m.group(2).lower()], t, flags=re.I)
    t = re.sub(r"\b(\d+)(st|nd|rd|th)\b", lambda m: ordinal(int(m.group(1))), t)

    # versions like 6.12.1 or v2.3, screen sizes like 1920x1080, 12k
    t = re.sub(r"\bv(\d+(?:\.\d+)+)\b", lambda m: "version " + " point ".join(words(p) for p in m.group(1).split(".")), t, flags=re.I)
    t = re.sub(r"\b(\d+(?:\.\d+){2,})\b", lambda m: " point ".join(words(p) for p in m.group(1).split(".")), t)
    t = re.sub(r"\b(\d{2,5})\s?x\s?(\d{2,5})\b", lambda m: words(m.group(1)) + " by " + words(m.group(2)), t)
    t = re.sub(r"(" + NUM + r")\s?k\b", lambda m: number_token(m.group(1)) + " thousand", t)
    # ranges and plain numbers
    t = re.sub(r"\b(\d+)\s?[-–]\s?(\d+)\b", lambda m: words(m.group(1)) + " to " + words(m.group(2)), t)
    t = re.sub(r"\b(1[1-9]\d\d|20\d\d)\b(?![,.]\d)", lambda m: year(int(m.group(1))) if not re.search(r"(?:people|items|files|users|times|views|points|steps)\s*$", t[:m.start()][-12:]) else words(m.group(1)), t)
    t = re.sub(r"\b(\d{1,3})\s?/\s?(\d{1,3})\b", lambda m: words(m.group(1)) + " out of " + words(m.group(2)), t)
    t = re.sub(r"(?<=\d)\s?x\b", " times", t)
    t = re.sub(NUM, lambda m: number_token(m.group(0)), t)

    # symbols and short forms
    for a, b in ((r"\be\.g\.", "for example"), (r"\bi\.e\.", "that is"), (r"\bvs\.?\b", "versus"), (r"\betc\.", "et cetera"),
                 (r"\s&\s", " and "), (r"\s\+\s", " plus "), (r"\s=\s", " equals "), (r"\s[→➜]\s", " to "), (r"~\s?(?=[a-z])", "about "),
                 (r"\s/\s", " slash "), (r"[×]", " times "), (r"\bGPU\b", "G P U"), (r"\bCPU\b", "C P U"), (r"\bRAM\b", "ram"),
                 (r"\bSSD\b", "S S D"), (r"\bUSB\b", "U S B"), (r"\bAPI\b", "A P I"), (r"\bURL\b", "U R L"), (r"\bNVIDIA\b", "Nvidia")):
        t = re.sub(a, b, t)
    t = re.sub(r"[*_#`|>]+", " ", t)
    t = re.sub(r"\s+", " ", t).strip()
    return t
