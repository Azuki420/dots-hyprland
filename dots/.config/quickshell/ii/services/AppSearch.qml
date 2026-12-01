pragma Singleton

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * - Eases fuzzy searching for applications by name
 * - Guesses icon name for window class name
 */
Singleton {
    id: root
    property bool sloppySearch: Config.options?.search.sloppy ?? false
    property real scoreThreshold: 0.2
    property var substitutions: ({
        "code-url-handler": "visual-studio-code",
        "Code": "visual-studio-code",
        "gnome-tweaks": "org.gnome.tweaks",
        "pavucontrol-qt": "pavucontrol",
        "wps": "wps-office2019-kprometheus",
        "wpsoffice": "wps-office2019-kprometheus",
        "footclient": "foot",
    })
    property var regexSubstitutions: [
        {
            "regex": /^steam_app_(\d+)$/,
            "replace": "steam_icon_$1"
        },
        {
            "regex": /Minecraft.*/,
            "replace": "minecraft"
        },
        {
            "regex": /.*polkit.*/,
            "replace": "system-lock-screen"
        },
        {
            "regex": /gcr.prompter/,
            "replace": "system-lock-screen"
        }
    ]

    // Deduped list to fix double icons
    readonly property list<DesktopEntry> list: Array.from(DesktopEntries.applications.values)
        .filter((app, index, self) => 
            index === self.findIndex((t) => (
                t.id === app.id
            ))
    )
    
    readonly property var preppedNames: list.map(a => ({
        name: Fuzzy.prepare(`${a.name} `),
        entry: a
    }))

    readonly property var preppedIcons: list.map(a => ({
        name: Fuzzy.prepare(`${a.icon} `),
        entry: a
    }))

    function fuzzyQuery(search: string): var { // Idk why list<DesktopEntry> doesn't work
        if (root.sloppySearch) {
            const results = list.map(obj => ({
                entry: obj,
                score: Levendist.computeScore(obj.name.toLowerCase(), search.toLowerCase())
            })).filter(item => item.score > root.scoreThreshold)
                .sort((a, b) => b.score - a.score)
            return results
                .map(item => item.entry)
        }

        return Fuzzy.go(search, preppedNames, {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
    }

    function iconExists(iconName) {
        if (!iconName || iconName.length == 0) return false;
        return (Quickshell.iconPath(iconName, true).length > 0) 
            && !iconName.includes("image-missing");
    }

    function getReverseDomainNameAppName(str) {
        return str.split('.').slice(-1)[0]
    }

    function getKebabNormalizedAppName(str) {
        return str.toLowerCase().replace(/\s+/g, "-");
    }

    function getUndescoreToKebabAppName(str) {
        return str.toLowerCase().replace(/_/g, "-");
    }

    property var appImageIconCache: ({})
    property var _probeQueue: []
    property int _probingPid: -1

    function probeAppImageIcon(pid) {
        if (!pid || pid <= 0) return;
        if (root.appImageIconCache[pid] !== undefined) return;
        if (root._probingPid === pid || root._probeQueue.includes(pid)) return;
        root._probeQueue.push(pid);
        if (!appImageProbeProc.running) {
            _startNextProbe();
        }
    }

    function _startNextProbe() {
        if (root._probeQueue.length === 0) {
            root._probingPid = -1;
            return;
        }
        const pid = root._probeQueue.shift();
        root._probingPid = pid;
        appImageProbeProc.command = [
            "bash", "-c",
            `appdir=$(tr '\\0' '\\n' < /proc/${pid}/environ 2>/dev/null | sed -n 's/^APPDIR=//p' | head -n 1); [ -n "$appdir" ] && [ -e "$appdir/.DirIcon" ] && readlink -f "$appdir/.DirIcon" || true`
        ];
        appImageProbeProc.running = true;
    }

    Process {
        id: appImageProbeProc
        stdout: StdioCollector {
            onStreamFinished: {
                const pid = root._probingPid;
                const resolved = text.trim();
                const updated = Object.assign({}, root.appImageIconCache);
                updated[pid] = resolved.length > 0 ? ("file://" + resolved) : "";
                root.appImageIconCache = updated;
                root._startNextProbe();
            }
        }
    }

    function getWindowIconPath(windowClass, windowTitle, pid) {
        const guessed = guessWindowIcon(windowClass, windowTitle);
        if (guessed !== "application-x-executable" && guessed !== "image-missing") {
            return Quickshell.iconPath(guessed, "image-missing");
        }
        if (pid > 0) {
            const cached = root.appImageIconCache[pid];
            if (cached && cached.length > 0) return cached;
            if (cached === undefined) {
                Qt.callLater(() => root.probeAppImageIcon(pid));
            }
        }
        return Quickshell.iconPath(guessed, "image-missing");
    }

    function guessWindowIcon(windowClass, windowTitle) {
        const isFallback = icon => !icon || icon === "image-missing" || icon === "application-x-executable";
        const genericClasses = ["python3", "python", "python2", "node", "nodejs", "electron", "java", "ruby", "bash", "sh", "zsh"];
        const isGenericClass = windowClass && genericClasses.includes(windowClass.toLowerCase());

        if (isGenericClass && windowTitle && windowTitle.length > 0) {
            const titleIcon = guessIcon(windowTitle);
            if (!isFallback(titleIcon)) return titleIcon;
        }

        const classIcon = guessIcon(windowClass);
        if (!isFallback(classIcon)) return classIcon;

        if (windowTitle && windowTitle.length > 0) {
            const titleIcon = guessIcon(windowTitle);
            if (!isFallback(titleIcon)) return titleIcon;
        }
        return classIcon;
    }

    function guessIcon(str) {
        if (!str || str.length == 0) return "image-missing";

        // Quickshell's desktop entry lookup
        const entry = DesktopEntries.byId(str);
        if (entry) return entry.icon;

        // Normal substitutions
        if (substitutions[str]) return substitutions[str];
        if (substitutions[str.toLowerCase()]) return substitutions[str.toLowerCase()];

        // Regex substitutions
        for (let i = 0; i < regexSubstitutions.length; i++) {
            const substitution = regexSubstitutions[i];
            const replacedName = str.replace(
                substitution.regex,
                substitution.replace,
            );
            if (replacedName != str) return replacedName;
        }

        // Icon exists -> return as is
        if (iconExists(str)) return str;


        // Simple guesses
        const lowercased = str.toLowerCase();
        if (iconExists(lowercased)) return lowercased;

        const reverseDomainNameAppName = getReverseDomainNameAppName(str);
        if (iconExists(reverseDomainNameAppName)) return reverseDomainNameAppName;

        const lowercasedDomainNameAppName = reverseDomainNameAppName.toLowerCase();
        if (iconExists(lowercasedDomainNameAppName)) return lowercasedDomainNameAppName;

        const kebabNormalizedGuess = getKebabNormalizedAppName(str);
        if (iconExists(kebabNormalizedGuess)) return kebabNormalizedGuess;

        const undescoreToKebabGuess = getUndescoreToKebabAppName(str);
        if (iconExists(undescoreToKebabGuess)) return undescoreToKebabGuess;

        // Search in desktop entries
        const iconSearchResults = Fuzzy.go(str, preppedIcons, {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
        if (iconSearchResults.length > 0) {
            const guess = iconSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        const nameSearchResults = root.fuzzyQuery(str);
        if (nameSearchResults.length > 0) {
            const guess = nameSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        // Quickshell's desktop entry lookup
        const heuristicEntry = DesktopEntries.heuristicLookup(str);
        if (heuristicEntry) return heuristicEntry.icon;

        // Give up
        return "application-x-executable";
    }
}
