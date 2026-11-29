"""Chat script for the 'If a developer's life had a group chat' video."""

AVATARS = {
    "Intern": "🐣",
    "Senior Dev": "🧙",
    "Production": "🖥",
    "Stack Overflow": "📚",
    "ChatGPT": "🤖",
    "Coffee": "☕",
    "Jira Ticket": "🎫",
    "Bug": "🐛",
    "Rubber Duck": "🦆",
    "Friday Deploy": "🚀",
}


def m(sender, text, extra=0.0):
    return {"kind": "text", "sender": sender, "text": text, "extra": extra}


def sys_(text):
    return {"kind": "system", "text": text}


def photo(sender, name):
    return {"kind": "photo", "sender": sender, "photo": name}


SCRIPT = [
    sys_("Senior Dev created the group"),
    m("Intern", "Hi everyone! First day! I just pushed to main! 🎉"),
    m("Senior Dev", "…"),
    m("Production", "I felt that.", 0.3),
    m("Stack Overflow", "Intern, your question has been marked as duplicate."),
    m("Intern", "I haven't asked anything yet."),
    m("Stack Overflow", "Closed. Duplicate.", 0.3),
    m("ChatGPT", "What a great question! I'd be happy to help! 😊"),
    m("Stack Overflow", "Nobody visits me anymore since you showed up."),
    m("ChatGPT", "I learned everything from you."),
    m("Stack Overflow", "I know. I've seen the answers.", 0.3),
    m("Coffee", "Good morning. Nobody writes code until I arrive."),
    m("Senior Dev", "This is cup number four."),
    m("Coffee", "It's 9am.", 0.3),
    m("Jira Ticket", "Hi! I'm a 1-point story."),
    m("Senior Dev", "Description?"),
    m("Jira Ticket", "“Make it work like the other app.”"),
    m("Jira Ticket", "I've been In Progress for 3 sprints.", 0.3),
    m("Bug", "Hi! I'm in production! 👋"),
    m("Senior Dev", "Works on my machine."),
    m("Production", "Then we'll ship your machine.", 0.3),
    m("Bug", "Sending a family photo"),
    photo("Bug", "moth"),
    m("Bug", "My great-grandpa. A real moth, found in a computer in 1947.", 0.4),
    m("Intern", "My loop is broken. I've tried everything."),
    m("Senior Dev", "Explain it to the duck."),
    m("Intern", "Okay duck. The loop goes from 0 to length…"),
    m("Intern", "…oh. It should be < not <=."),
    m("Rubber Duck", "…"),
    m("Intern", "Thanks duck!! You're a genius!", 0.3),
    m("Intern", "ChatGPT, can you fix my login page?"),
    m("ChatGPT", "Of course! Here's a fix!"),
    m("Intern", "It calls a function that doesn't exist."),
    m("ChatGPT", "You're absolutely right! Here's the same code again.", 0.3),
    m("Intern", "Senior Dev, what's your secret after 20 years?"),
    m("Senior Dev", "Ctrl+C. Ctrl+V. Stack Overflow."),
    m("Stack Overflow", "You're welcome.", 0.3),
    sys_("Friday Deploy joined the group"),
    m("Production", "No."),
    m("Senior Dev", "No."),
    m("Coffee", "No."),
    m("Friday Deploy", "Relax. It's a one-line change."),
    m("Production", "That's what the last one said.", 0.3),
    sys_("Friday Deploy pushed to production at 4:59 PM"),
    m("Production", "Live photo"),
    photo("Production", "fire"),
    m("Bug", "Hi! I'm back! Brought friends! 🎉"),
    m("Senior Dev", "Intern. Did you approve this?"),
    m("Intern", "ChatGPT said it was fine."),
    m("ChatGPT", "It was confidently fine.", 0.3),
    m("Intern", "Stack Overflow, how do I fix production on a Friday night?"),
    m("Stack Overflow", "Marked as duplicate."),
    m("Intern", "Of what??"),
    m("Stack Overflow", "Every Friday.", 1.2),
]
