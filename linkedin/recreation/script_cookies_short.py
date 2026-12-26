"""Short cut (< 1 min) of the cookie-baking chat.

Render with: CHAT_SCRIPT=script_cookies_short python3 render.py ...
"""
from script import m, sys_
from script_cookies import AVATARS, CONFIG, ME  # noqa: F401  (same look and cast)

CONFIG = dict(CONFIG, members="C, Python, JavaScript, SQL")  # only who speaks in this cut

SCRIPT = [
    sys_("C created the group \u201cCookie Baking\u201d"),
    m("C", "Christmas cookie baking at my place. Bring ingredients."),
    m("Python", "Step 1: \u2018Use one cup of butter.\u2019"),
    m("C", "How big is a cup?"),
    m("Python", "…a cup."),
    m("C", "The size of a cup is implementation-defined.", 0.3),
    m("JavaScript", "I'll preheat the oven to 350."),
    m("JavaScript", "Typed '350' + 0 just to be sure it's a number."),
    m("JavaScript", "Why is the oven at 3500?", 0.4),
    m("SQL", "Hey. Who emptied the cookie jar?"),
    m("SQL", "Someone ran DELETE FROM cookie_jar;"),
    m("SQL", "With no WHERE clause.", 0.3),
    m("Python", "…I only wanted ONE cookie.", 0.3),
    m("C", "Okay. The last tray is done. Let's eat."),
    m("JavaScript", "WAIT."),
    m("JavaScript", "Before you eat, you have to accept the cookies."),
    m("JavaScript", "[Accept All]  [Manage Preferences]"),
    m("Python", "Reject all."),
    m("JavaScript", "Okay! Saving a cookie to remember that you rejected cookies.", 1.4),
]
