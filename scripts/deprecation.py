#!/usr/bin/env python3
"""SessionStart hook: tell the user ClaudeWatch is replaced by lookout ([HK-07]).

ClaudeWatch continues as lookout, and only lookout gets new releases. This
notice is what reaches an existing install: every session start shows the user
the commands that switch over, named for the marketplace ClaudeWatch came from,
and gives the agent the same facts so it can answer a question about them.

ClaudeWatch keeps screening until it is uninstalled, so there is no window
where neither plugin guards the session. Running both screens every call
twice, which is why the notice changes once lookout is installed.

Never blocks and never fails the session: every error ends in silence, exit 0.
"""

import json
import os
import sys

FALLBACK_MARKETPLACE = "chris-peterson"


def marketplace_of(plugin_root):
    """The marketplace an installed copy came from.

    An install lives at <config>/plugins/cache/<marketplace>/<plugin>/<version>;
    a working copy run with --plugin-dir has no marketplace in its path.
    """
    parts = os.path.normpath(plugin_root).split(os.sep)
    if len(parts) >= 4 and parts[-4] == "cache":
        return parts[-3]
    return FALLBACK_MARKETPLACE


def lookout_installed(config_dir):
    path = os.path.join(config_dir, "plugins", "installed_plugins.json")
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        return False
    plugins = data.get("plugins", data) if isinstance(data, dict) else {}
    return any(str(key).split("@", 1)[0] == "lookout" for key in plugins)


def notice(marketplace, has_lookout):
    uninstall = f"claude plugin uninstall ClaudeWatch@{marketplace}"
    install = f"claude plugin install lookout@{marketplace}"
    if has_lookout:
        user = (
            "ClaudeWatch is replaced by lookout, which is already installed, so "
            "every command is screened twice. Uninstall ClaudeWatch: "
            f"`{uninstall}`"
        )
    else:
        user = (
            "ClaudeWatch is replaced by lookout and gets no more updates. "
            f"Switch over: `{install}` then `{uninstall}`. "
            "lookout copies your ClaudeWatch rule overrides on its first session."
        )
    agent = (
        "# ClaudeWatch is deprecated\n\n"
        "ClaudeWatch continues as lookout (https://github.com/chris-peterson/lookout), "
        "and only lookout gets new releases. The user has been shown how to switch. "
        "If they ask, the commands are "
        + ("" if has_lookout else f"`{install}` and ")
        + f"`{uninstall}`. Don't run them yourself: installing and uninstalling "
        "plugins is the user's call. ClaudeWatch keeps screening until it is "
        "uninstalled."
    )
    return {
        "systemMessage": user,
        "hookSpecificOutput": {
            "hookEventName": "SessionStart",
            "additionalContext": agent,
        },
    }


def main():
    try:
        plugin_root = os.environ.get("CLAUDE_PLUGIN_ROOT") or os.path.dirname(
            os.path.dirname(os.path.abspath(__file__))
        )
        config_dir = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(
            os.path.expanduser("~"), ".claude"
        )
        out = notice(marketplace_of(plugin_root), lookout_installed(config_dir))
        sys.stdout.write(json.dumps(out) + "\n")
    except Exception:  # a notice must never cost the user their session
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
