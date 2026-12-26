"""Chat script: 'If programming languages baked Christmas cookies'.

Render with: CHAT_SCRIPT=script_cookies python3 render.py ...
"""
from script import m, photo, sys_

ME = "C"  # C hosts the bake: shown as "you" (blue bubbles, right side)

AVATARS = {  # plain text badges in adesso blue, no third-party logos
    "C": "C",
    "Python": "Py",
    "JavaScript": "JS",
    "C++": "C++",
    "Java": "Jv",
    "Go": "Go",
    "SQL": "SQL",
}

CONFIG = {
    "title": "If programming languages baked cookies",
    "group": "Cookie Baking",
    "group_icon": "🍪",
    "members": "C, Python, JavaScript, C++, Java, Go, SQL",
    "hashtag": "#DevLife",
    "intro": ["If programming", "languages baked", "Christmas", "cookies 🍪"],
    "outro": ["Which language", "bakes like you?"],
    "outro_small": ["Tell us in the comments.", "We accept all cookies. 🍪"],
}

SCRIPT = [
    sys_("C created the group \u201cCookie Baking\u201d"),
    m("C", "Christmas cookie baking at my place. Bring ingredients."),
    m("Python", "I printed the recipe."),
    m("Python", "Step 1: \u2018Use one cup of butter.\u2019"),
    m("C", "How big is a cup?"),
    m("Python", "…a cup."),
    m("C", "The size of a cup is implementation-defined.", 0.3),
    m("JavaScript", "I'll preheat the oven to 350."),
    m("JavaScript", "Typed '350' + 0 just to be sure it's a number."),
    m("JavaScript", "Why is the oven at 3500?", 0.4),
    m("C++", "I brought cookie cutters."),
    m("C++", "Actually, one cookie cutter. It's a template."),
    m("C++", "Works with ANY type of dough."),
    m("C", "What if it's the wrong dough?"),
    m("C++", "Then you get a 200-line error message.", 0.3),
    m("Java", "First, we need a CookieFactory."),
    m("Python", "It's one cookie."),
    m("Java", "And a CookieFactoryFactory to make the factory.", 0.3),
    m("Python", "Sending my gingerbread man 🎄"),
    photo("Python", "gingerbread"),
    m("Go", "He looks happy."),
    m("Python", "He's indented properly. That's why.", 0.3),
    m("C", "I added 256 cups of sugar."),
    m("Python", "WHY"),
    m("C", "I stored the sugar in an unsigned char."),
    m("C", "So it wrapped around. Now it's 0. Sugar-free.", 0.4),
    m("C", "Is anyone watching the oven?"),
    m("C", "Sending a photo. It's beeping."),
    photo("C", "smoke"),
    m("JavaScript", "That's just a warning. Ignore it like the console.", 0.3),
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
