import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Replaces rofi: a Spotlight-style search over everything, plus apps, cliphist history,
// a file browser and an emoji picker as their own tabs.
// `qs ipc call launcher <search|toggle|clipboard|files|emoji>` opens it in that mode.
Scope {
    id: root

    readonly property var modes: [
        {
            mode: "all",
            label: "All"
        },
        {
            mode: "apps",
            label: "Apps"
        },
        {
            mode: "files",
            label: "Files"
        },
        {
            mode: "clipboard",
            label: "Clipboard"
        },
        {
            mode: "emoji",
            label: "Emoji"
        }
    ]

    // Glyphs are Nerd Font codepoints (Font Awesome brands).
    readonly property var quicklinks: [
        {
            key: "g",
            name: "Google",
            glyph: "\uf1a0",
            search: "https://www.google.com/search?q=%s",
            home: "https://www.google.com"
        },
        {
            key: "gh",
            name: "GitHub",
            glyph: "",
            search: "https://github.com/search?q=%s&type=repositories",
            home: "https://github.com"
        },
        {
            key: "yt",
            name: "YouTube",
            glyph: "",
            search: "https://www.youtube.com/results?search_query=%s",
            home: "https://www.youtube.com"
        }
    ]

    // The keybinds popup, opened by the Keybinds entry.
    property var keybinds: null
    property bool open: false
    property string mode: "apps"
    property string query: ""
    property var clipEntries: []
    property var fileEntries: []
    property var searchEntries: []
    property bool searchPending: false
    property var glyphs: []
    property var executables: ({})
    property bool showHidden: false

    readonly property string home: Quickshell.env("HOME")
    property string cwd: home

    readonly property bool wide: mode !== "apps" && mode !== "emoji"
    readonly property string q: query.trim().toLowerCase()
    // A leading ' in Files lists only matches below cwd, skipping the filtered folder listing.
    readonly property bool deepSearch: mode === "files" && q.startsWith("'")
    // All searches files below home as you type; Files also searches below cwd.
    readonly property string searchTerm: deepSearch ? q.slice(1).trim() : q.length >= 2 && (mode === "files" || mode === "all" && !q.startsWith("!")) ? q : ""
    readonly property string searchDir: mode === "all" ? home : cwd
    readonly property string searchKey: `${searchDir}|${searchTerm}|${mode === "files" && showHidden}`
    readonly property var results: {
        switch (mode) {
        case "clipboard":
            return filterClips(clipEntries, q);
        case "files":
            return deepSearch ? rankSearch(searchEntries, searchTerm) : filterFiles(fileEntries, q).concat(nestedMatches());
        case "emoji":
            return filterGlyphs(glyphs, q);
        case "all":
            return allResults(query.trim(), q);
        default:
            return appResults(query.trim(), q);
        }
    }
    readonly property var current: results[list.currentIndex] ?? null

    readonly property string previewDir: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-clipboard"

    function toggle(newMode) {
        if (open && mode === newMode)
            open = false;
        else
            show(newMode);
    }

    function show(newMode) {
        if (newMode !== mode)
            searchEntries = [];
        mode = newMode;
        open = true;
        if (mode === "clipboard" || mode === "all")
            restart(clipList);
        else if (mode === "files")
            restart(fileList);
    }

    function cycleMode(step) {
        const i = modes.findIndex(m => m.mode === mode);
        show(modes[(i + step + modes.length) % modes.length].mode);
    }

    function resetInput() {
        query = "";
        search.text = "";
        list.currentIndex = 0;
        list.positionViewAtBeginning();
        search.forceActiveFocus();
    }

    // Restarting a running Process in the same tick is unreliable, so wait for it to stop.
    function restart(proc) {
        if (proc.running) {
            proc.running = false;
            Qt.callLater(() => proc.running = true);
        } else {
            proc.running = true;
        }
    }

    function isSubsequence(q, s) {
        let i = 0;
        for (let j = 0; j < s.length && i < q.length; j++)
            if (s[j] === q[i])
                i++;
        return i === q.length;
    }

    function escapeHtml(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    // Returns StyledText with the query's matches tinted. Each word marks its first
    // occurrence (preferring a word start); a single word that only matches as a
    // subsequence marks those letters. `focus` trims long text so the match stays visible.
    function highlight(text, q, focus) {
        // Rows can briefly hold an item from the previous mode while switching.
        text = text ?? "";
        if (q === "")
            return escapeHtml(text);
        const lower = text.toLowerCase();
        if (lower.length !== text.length)
            return escapeHtml(text);
        const marks = new Array(text.length).fill(false);
        const words = q.split(/\s+/);
        for (const w of words) {
            let at = -1;
            for (let i = lower.indexOf(w); i >= 0; i = lower.indexOf(w, i + 1)) {
                if (at < 0)
                    at = i;
                if (i === 0 || /[\s\-_.:\/]/.test(lower[i - 1])) {
                    at = i;
                    break;
                }
            }
            if (at >= 0) {
                marks.fill(true, at, at + w.length);
            } else if (words.length === 1) {
                for (let i = 0, j = 0; i < lower.length && j < w.length; i++)
                    if (lower[i] === w[j]) {
                        marks[i] = true;
                        j++;
                    }
            }
        }
        let start = 0;
        const first = marks.indexOf(true);
        if (focus && first > 40)
            start = first - 16;
        let out = start > 0 ? "…" : "";
        for (let i = start; i < text.length;) {
            let j = i;
            while (j < text.length && marks[j] === marks[i])
                j++;
            const chunk = escapeHtml(text.slice(i, j));
            out += marks[i] ? `<font color="${Theme.match}"><b>${chunk}</b></font>` : chunk;
            i = j;
        }
        return out;
    }

    function copyText(text) {
        Quickshell.execDetached(["wl-copy", "--", text]);
    }

    // Types into whichever window gets focus back once the launcher closes.
    function typeText(text) {
        Quickshell.execDetached(["sh", "-c", 'sleep 0.2; wtype -- "$1"', "sh", text]);
    }

    // Apps

    function appResults(raw, q) {
        const apps = rankApps(DesktopEntries.applications.values, q);
        const top = [];
        const value = calculate(raw);
        if (value !== null)
            top.push({
                kind: "calc",
                name: value,
                detail: raw,
                value
            });
        top.push(...shellEntries(q));
        const link = quicklinkFor(raw);
        if (link)
            top.push(link);
        // Nothing launchable matched: offer the query as a web search instead.
        const fallback = q !== "" && apps.length === 0 && top.length === 0 ? quicklinks.map(l => linkItem(l, raw)) : [];
        return top.concat(apps, fallback);
    }

    // Rows in single-source tabs are that tab's kind; the All tab tags each non-app item.
    function kindOf(item) {
        if (!item)
            return "";
        return item.kind ?? ({
                    all: "app",
                    apps: "app",
                    files: "file",
                    clipboard: "clip",
                    emoji: "glyph"
                })[mode];
    }

    function sectionOf(item) {
        return mode === "all" ? item?.section ?? "Applications" : "";
    }

    // Entries that open other parts of the shell.
    function shellEntries(q) {
        if (q.length < 2 || !keybinds)
            return [];
        if (!["keybinds", "keyboard", "shortcuts", "hotkeys", "bindings", "cheatsheet"].some(w => w.startsWith(q)))
            return [];
        return [{
                kind: "keys",
                section: "Shell",
                name: "Keybinds",
                detail: `${keybinds.count} shortcuts`
            }];
    }

    function commandItem(cmd) {
        return {
            kind: "cmd",
            section: "Run",
            name: cmd,
            detail: "Run command",
            cmd
        };
    }

    // Spotlight-style: a few results from every source, grouped into sections.
    function allResults(raw, q) {
        const tag = (section, kind, items) => items.map(i => Object.assign({
                        kind,
                        section
                    }, i));
        if (raw.startsWith("!")) {
            const cmd = raw.slice(1).trim();
            return cmd ? [commandItem(cmd)] : [];
        }
        const out = [];
        const value = calculate(raw);
        if (value !== null)
            out.push({
                kind: "calc",
                section: "Calculator",
                name: value,
                detail: raw,
                value
            });
        const link = quicklinkFor(raw);
        if (link)
            out.push(Object.assign({
                section: "Web"
            }, link));
        // Apps are DesktopEntry objects, so they stay untagged; sectionOf() files them under Applications.
        // Scattered-letter app matches are noise next to the other sources.
        const apps = rankApps(DesktopEntries.applications.values, q).filter(a => q === "" || appScore(a, q) >= 40).slice(0, q === "" ? 8 : 5);
        out.push(...apps);
        out.push(...shellEntries(q));
        if (q === "")
            return out;
        // Offer to run the text when it starts with a command, unless that just repeats an app above.
        const first = raw.split(/\s+/)[0];
        if (executables[first] && (raw.includes(" ") || !apps.some(a => a.name.toLowerCase().startsWith(first.toLowerCase()))))
            out.push(commandItem(raw));
        out.push(...tag("Files", "file", rankSearch(searchEntries, searchTerm).slice(0, 6)));
        if (q.length >= 2) {
            const word = q.split(/\s+/)[0];
            out.push(...tag("Emoji & Symbols", "glyph", filterGlyphs(glyphs, q).filter(g => g.words.some(w => w.startsWith(word))).slice(0, 4)));
        }
        if (q.length >= 3)
            out.push(...tag("Clipboard", "clip", filterClips(clipEntries, q).filter(c => !c.image).slice(0, 3)));
        if (!link)
            out.push(...quicklinks.map(l => Object.assign({
                        section: "Web"
                    }, linkItem(l, raw))));
        return out;
    }

    function runCommand(cmd, inTerminal) {
        Quickshell.execDetached(inTerminal ? ["kitty", "--hold", "--directory", home, "sh", "-c", cmd] : ["sh", "-c", 'cd && eval "$1"', "sh", cmd]);
        open = false;
    }

    // What the preview pane shows for items without a file or clipboard preview.
    function infoFor(item) {
        switch (kindOf(item)) {
        case "app":
            return {
                image: Quickshell.iconPath(item.icon, true),
                title: item.name,
                subtitle: [item.genericName, item.comment].filter(Boolean).join("\n"),
                footer: item.command?.join(" ") ?? ""
            };
        case "glyph":
            return {
                glyph: item.char,
                glyphSize: 72,
                title: item.name,
                subtitle: item.keywords,
                footer: codepoints(item.char)
            };
        case "calc":
            return {
                glyph: item.value,
                glyphSize: 32,
                title: "",
                subtitle: item.detail,
                footer: "Enter copy  ·  Shift+Enter type"
            };
        case "link":
            return {
                glyph: item.glyph,
                glyphSize: 56,
                title: item.name,
                subtitle: item.url,
                footer: ""
            };
        case "keys":
            return {
                icon: Icons.keyboard,
                title: item.name,
                subtitle: item.detail,
                footer: ""
            };
        case "cmd":
            return {
                icon: Icons.terminal,
                title: item.cmd,
                subtitle: "",
                footer: "Enter run  ·  Ctrl+Enter run in terminal"
            };
        default:
            return null;
        }
    }

    function linkItem(link, term) {
        const url = term ? link.search.replace("%s", encodeURIComponent(term)) : link.home;
        return {
            kind: "link",
            glyph: link.glyph,
            name: term ? `Search ${link.name} for “${term}”` : `Open ${link.name}`,
            detail: url.replace(/^https:\/\/(www\.)?/, ""),
            url
        };
    }

    // Like a browser's address bar: a scheme, localhost, an IP, or a dotted name
    // ending in a known TLD is a URL; anything else stays a search.
    function urlItem(raw) {
        const text = raw.trim();
        if (/\s/.test(text))
            return null;
        const host = text.replace(/^[a-z][\w+.-]*:\/\//i, "").split(/[/?#]/)[0].replace(/:\d+$/, "").toLowerCase();
        const scheme = /^(https?|ftp|file):\/\//i.test(text);
        const known = /^localhost$|^(\d{1,3}\.){3}\d{1,3}$/.test(host) || /^([a-z0-9-]+\.)+(com|org|net|io|dev|app|ai|co|me|gg|tv|sh|so|to|ly|xyz|info|edu|gov|in|uk|us|de|fr|jp|eu|ca|au|nl|ru|cn|br|it|es|se|ch|be|page|site|blog|tech|cloud|wiki|moe)$/.test(host);
        if (!scheme && !known)
            return null;
        const url = scheme ? text : `${/^(localhost|[\d.]+)(:|\/|$)/.test(text) ? "http" : "https"}://${text}`;
        return {
            kind: "link",
            glyph: "\uf0ac",
            name: `Open ${text}`,
            detail: url,
            url
        };
    }

    function quicklinkFor(raw) {
        const url = urlItem(raw);
        if (url)
            return url;
        const lower = raw.toLowerCase();
        for (const link of quicklinks)
            // A bare one-letter key is too likely the start of an app name.
            if ((lower === link.key && link.key.length > 1) || lower.startsWith(link.key + " "))
                return linkItem(link, raw.slice(link.key.length).trim());
        return null;
    }

    // Recursive-descent evaluator. Returns the formatted result, or null unless the
    // whole text parses and uses at least one operator, function or constant.
    function calculate(text) {
        const funcs = {
            sqrt: Math.sqrt,
            cbrt: Math.cbrt,
            abs: Math.abs,
            sin: Math.sin,
            cos: Math.cos,
            tan: Math.tan,
            asin: Math.asin,
            acos: Math.acos,
            atan: Math.atan,
            ln: Math.log,
            log: Math.log10,
            log2: Math.log2,
            exp: Math.exp,
            round: Math.round,
            floor: Math.floor,
            ceil: Math.ceil
        };
        const consts = {
            pi: Math.PI,
            tau: 2 * Math.PI,
            e: Math.E
        };
        const src = text.replace(/,/g, "").replace(/×/g, "*").replace(/÷/g, "/");
        const re = /\s*(0x[0-9a-f]+|(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?|[a-z][a-z0-9]*|\*\*|[-+*\/%^()!])/iy;
        const tokens = [];
        let end = 0;
        for (;;) {
            re.lastIndex = end;
            const m = re.exec(src);
            if (!m)
                break;
            tokens.push(m[1].toLowerCase());
            end = re.lastIndex;
        }
        if (tokens.length < 2 || src.slice(end).trim() !== "")
            return null;
        if (!tokens.some(t => /^(\*\*|[-+*\/%^!])$/.test(t) || t in funcs || t in consts))
            return null;

        let i = 0;
        const peek = () => tokens[i];
        const isOperand = t => t !== undefined && (t === "(" || /^[\d.a-z]/.test(t));

        function expr() {
            let v = term();
            while (peek() === "+" || peek() === "-")
                v = tokens[i++] === "+" ? v + term() : v - term();
            return v;
        }
        function term() {
            let v = unary();
            for (;;) {
                const t = peek();
                if (t === "*" || t === "/" || t === "%") {
                    i++;
                    const r = unary();
                    v = t === "*" ? v * r : t === "/" ? v / r : v % r;
                } else if (isOperand(t)) {
                    v *= unary();
                } else {
                    return v;
                }
            }
        }
        function unary() {
            if (peek() === "-") {
                i++;
                return -unary();
            }
            if (peek() === "+") {
                i++;
                return unary();
            }
            return power();
        }
        function power() {
            const base = postfix();
            if (peek() === "^" || peek() === "**") {
                i++;
                return Math.pow(base, unary());
            }
            return base;
        }
        function postfix() {
            let v = primary();
            while (peek() === "!") {
                i++;
                if (v < 0 || v > 170 || v !== Math.floor(v))
                    throw new Error("factorial");
                let f = 1;
                for (let k = 2; k <= v; k++)
                    f *= k;
                v = f;
            }
            return v;
        }
        function primary() {
            const t = tokens[i++];
            if (t === "(") {
                const v = expr();
                // Unclosed parentheses are fine at the end, so results show while typing.
                if (peek() === ")")
                    i++;
                else if (peek() !== undefined)
                    throw new Error("paren");
                return v;
            }
            if (t === undefined)
                throw new Error("end");
            if (t.startsWith("0x"))
                return parseInt(t, 16);
            if (/^[\d.]/.test(t))
                return parseFloat(t);
            if (t in consts)
                return consts[t];
            if (t in funcs)
                return funcs[t](peek() === "(" ? primary() : unary());
            throw new Error("token");
        }

        try {
            const v = expr();
            if (i !== tokens.length || !isFinite(v))
                return null;
            const r = Number(v.toPrecision(12));
            return Math.abs(r) >= 1e21 ? r.toExponential() : String(r);
        } catch (e) {
            return null;
        }
    }

    function rankApps(entries, q) {
        const uses = history.counts;
        const scored = [];
        for (const app of entries) {
            if (app.noDisplay)
                continue;
            const score = q === "" ? 0 : appScore(app, q);
            if (score < 0)
                continue;
            scored.push({
                app,
                score: score + Math.log2(1 + (uses[app.id] ?? 0)) * 8
            });
        }
        scored.sort((a, b) => b.score - a.score || a.app.name.localeCompare(b.app.name));
        return scored.map(s => s.app);
    }

    // -1 means no match. Name matches beat matches on secondary fields.
    function appScore(app, q) {
        const name = app.name.toLowerCase();
        if (name.startsWith(q))
            return 100;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 80;
        if (name.includes(q))
            return 60;
        const extra = [app.genericName, app.comment, app.id, ...(app.keywords ?? [])].join(" ").toLowerCase();
        if (extra.includes(q))
            return 40;
        return isSubsequence(q, name) ? 20 : -1;
    }

    // Clipboard

    // `cliphist list` prints "<id>\t<preview>"; images preview as "[[ binary data 48 KiB png 1193x589 ]]".
    function parseClips(text) {
        const entries = [];
        for (const line of text.split("\n")) {
            const tab = line.indexOf("\t");
            if (tab < 0)
                continue;
            const preview = line.slice(tab + 1);
            const image = preview.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
            entries.push({
                id: line.slice(0, tab),
                text: preview,
                image: image !== null,
                size: image?.[1] ?? "",
                format: image?.[2] ?? "",
                dims: image ? `${image[3]}×${image[4]}` : ""
            });
        }
        return entries;
    }

    function filterClips(entries, q) {
        if (q === "")
            return entries;
        const words = q.split(/\s+/);
        return entries.filter(e => {
            const hay = (e.image ? `image ${e.format} ${e.dims}` : e.text).toLowerCase();
            return words.every(w => hay.includes(w));
        });
    }

    // Copies the entry, then pastes it into the window that regains focus.
    // Terminals take Ctrl+Shift+V, everything else Ctrl+V.
    function pasteClip(item) {
        Quickshell.execDetached(["sh", "-c", `cliphist decode "$1" | wl-copy
sleep 0.2
app=$(mmsg get focusing-client 2>/dev/null | grep -o '"appid":"[^"]*"' | tr A-Z a-z)
case $app in
*kitty*|*foot*|*alacritty*|*wezterm*|*ghostty*|*ptyxis*|*konsole*|*xterm*|*terminal*|*scratch-term*)
    wtype -M ctrl -M shift -k v -m shift -m ctrl ;;
*) wtype -M ctrl -k v -m ctrl ;;
esac`, "sh", item.id]);
    }

    function deleteClip(item) {
        if (kindOf(item) !== "clip")
            return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist delete', "sh", item.id]);
        const index = list.currentIndex;
        clipEntries = clipEntries.filter(e => e.id !== item.id);
        list.currentIndex = Math.min(index, list.count - 1);
    }

    // Emoji and symbols

    function parseGlyphs(text) {
        return JSON.parse(text).map(g => {
            const name = g.n.toLowerCase();
            return {
                char: g.c,
                name: g.n,
                keywords: g.k,
                lname: name,
                hay: name + " " + g.k.toLowerCase(),
                words: name.split(/[\s:\-]+/)
            };
        });
    }

    function codepoints(char) {
        return Array.from(char ?? "").filter(c => c !== "\ufe0f" && c !== "\u200d").map(c => "U+" + c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")).join(" ");
    }

    function filterGlyphs(entries, q) {
        const uses = history.glyphs;
        const words = q === "" ? [] : q.split(/\s+/);
        const scored = [];
        for (let i = 0; i < entries.length; i++) {
            const g = entries[i];
            let score = 0;
            if (words.length) {
                if (!words.every(w => g.hay.includes(w)))
                    continue;
                // Exact and prefix name matches first, then names where more query words start a word.
                score = (g.lname === q ? 60 : g.lname.startsWith(q) ? 30 : 0) + 10 * words.filter(w => g.words.some(n => n.startsWith(w))).length + (g.lname.includes(words[0]) ? 5 : 0);
            }
            scored.push({
                g,
                i,
                score: score + Math.log2(1 + (uses[g.char] ?? 0)) * 8
            });
        }
        // With a query, shorter names are closer matches; without one, keep the Unicode order.
        scored.sort((a, b) => b.score - a.score || (words.length ? a.g.lname.length - b.g.lname.length : 0) || a.i - b.i);
        return scored.slice(0, 300).map(s => s.g);
    }

    // Files

    function prettyPath(path) {
        if (path === home)
            return "~";
        return path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }

    function joinPath(dir, name) {
        return dir === "/" ? "/" + name : `${dir}/${name}`;
    }

    function parentOf(path) {
        const i = path.lastIndexOf("/");
        return i <= 0 ? "/" : path.slice(0, i);
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function humanSize(bytes) {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let i = 0;
        while (bytes >= 1024 && i < units.length - 1) {
            bytes /= 1024;
            i++;
        }
        return `${i === 0 ? bytes : bytes.toFixed(1)} ${units[i]}`;
    }

    function fileGlyph(entry) {
        if (entry.dir)
            return Icons.folder;
        const name = entry.name ?? "";
        const ext = name.includes(".") ? name.split(".").pop().toLowerCase() : "";
        if (["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "avif", "heic"].includes(ext))
            return Icons.fileImage;
        if (["zip", "tar", "gz", "xz", "zst", "bz2", "7z", "rar", "rpm", "deb"].includes(ext))
            return Icons.fileArchive;
        if (["mp3", "flac", "wav", "ogg", "opus", "m4a"].includes(ext))
            return Icons.fileMusic;
        if (["c", "h", "cpp", "hpp", "rs", "go", "py", "js", "ts", "tsx", "jsx", "qml", "sh", "zsh", "lua", "java", "json", "toml", "yaml", "yml", "kdl", "conf", "html", "css"].includes(ext))
            return Icons.fileCode;
        if (["txt", "md", "pdf", "doc", "docx", "odt", "log", "csv", "tex"].includes(ext))
            return Icons.fileText;
        return Icons.file;
    }

    // Lines come from `find -printf '%Y\t%s\t%T@\t%f\n'`: type, size, mtime, name.
    function parseFiles(dir, text) {
        const entries = [];
        for (const line of text.split("\n")) {
            const parts = line.split("\t");
            if (parts.length < 4)
                continue;
            const name = parts.slice(3).join("\t");
            entries.push({
                name,
                path: joinPath(dir, name),
                dir: parts[0] === "d",
                size: Number(parts[1]),
                mtime: Number(parts[2])
            });
        }
        return entries;
    }

    function fileScore(name, q) {
        if (name.startsWith(q))
            return 3;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q)))
            return 2;
        if (name.includes(q))
            return 1;
        return isSubsequence(q, name) ? 0 : -1;
    }

    function filterFiles(entries, q) {
        const hidden = showHidden || q.startsWith(".");
        const scored = [];
        for (const entry of entries) {
            if (!hidden && entry.name.startsWith("."))
                continue;
            const score = q === "" ? 0 : fileScore(entry.name.toLowerCase(), q);
            if (score >= 0)
                scored.push({
                    entry,
                    score
                });
        }
        scored.sort((a, b) => b.score - a.score || b.entry.dir - a.entry.dir || a.entry.name.localeCompare(b.entry.name, undefined, {
            numeric: true,
            sensitivity: "base"
        }));
        return scored.map(s => s.entry);
    }

    // Lines come from `stat -L --printf '%F\t%s\t%Y\t%n\n'`: type, size, mtime, path.
    function parseSearch(text) {
        const entries = [];
        for (const line of text.split("\n")) {
            const parts = line.split("\t");
            if (parts.length < 4)
                continue;
            // fd prints folders with a trailing slash.
            const path = parts.slice(3).join("\t").replace(/(.)\/+$/, "$1");
            entries.push({
                name: path.slice(path.lastIndexOf("/") + 1),
                path,
                dir: parts[0] === "directory",
                size: Number(parts[1]),
                mtime: Number(parts[2])
            });
        }
        return entries;
    }

    // fd already matched the words in order; rank by how well the first one fits the name, then by depth.
    function rankSearch(entries, term) {
        if (term === "")
            return [];
        const first = term.split(/\s+/)[0];
        return entries.map(entry => ({
                    entry,
                    score: fileScore(entry.name.toLowerCase(), first),
                    depth: entry.path.split("/").length
                })).sort((a, b) => b.score - a.score || a.depth - b.depth || a.entry.name.localeCompare(b.entry.name)).slice(0, 300).map(s => s.entry);
    }

    // Search hits inside subfolders of cwd; direct children are already in the folder listing.
    // The first word check drops results left over from a previous query or folder.
    function nestedMatches() {
        if (searchTerm === "")
            return [];
        const first = searchTerm.split(/\s+/)[0];
        const prefix = cwd === "/" ? "/" : cwd + "/";
        return rankSearch(searchEntries, searchTerm).filter(e => e.path.startsWith(prefix) && parentOf(e.path) !== cwd && fileScore(e.name.toLowerCase(), first) >= 0);
    }

    function relativeDir(item) {
        const dir = parentOf(item.path ?? "");
        if (mode === "all")
            return prettyPath(dir);
        if (dir === cwd)
            return "";
        return dir.startsWith(cwd + "/") ? dir.slice(cwd === "/" ? 1 : cwd.length + 1) : prettyPath(dir);
    }

    function startSearch() {
        if (searchTerm === "") {
            searchEntries = [];
            searchPending = false;
            return;
        }
        searchPending = true;
        fileSearch.args = [searchKey, searchTerm.split(/\s+/).map(w => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join(".*"), mode === "files" && showHidden ? "1" : "", searchDir];
        restart(fileSearch);
    }

    function navigate(dir) {
        cwd = dir;
        fileEntries = [];
        resetInput();
        restart(fileList);
    }

    // Typing "/" or "~" jumps there; ending a name with "/" enters the best matching folder.
    function handleFileQuery(text) {
        if (text.startsWith("'"))
            return false;
        if (text === "/"|| text === "~" || text === "~/") {
            navigate(text === "/" ? "/" : home);
            return true;
        }
        if (text.length > 1 && text.endsWith("/")) {
            const name = text.slice(0, -1).toLowerCase();
            const dirs = results.filter(e => e.dir);
            const target = dirs.find(e => e.name.toLowerCase() === name) ?? dirs[0];
            if (target) {
                navigate(target.path);
                return true;
            }
        }
        return false;
    }

    function targetDir(item) {
        return !item ? cwd : item.dir ? item.path : parentOf(item.path);
    }

    function openInFileManager(item) {
        const showFile = item && !item.dir;
        const uri = fileUrl(showFile ? item.path : targetDir(item));
        Quickshell.execDetached(["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path", "/org/freedesktop/FileManager1", "--method", showFile ? "org.freedesktop.FileManager1.ShowItems" : "org.freedesktop.FileManager1.ShowFolders", `['${uri.replace(/'/g, "%27")}']`, ""]);
        open = false;
    }

    function openInTerminal(item) {
        Quickshell.execDetached(["kitty", "--directory", targetDir(item)]);
        open = false;
    }

    // Shared

    // `paste` (Shift+Enter) puts the result straight into the previously focused window.
    function activate(item, paste) {
        if (!item)
            return;
        switch (kindOf(item)) {
        case "file":
            if (paste) {
                typeText(item.path);
            } else if (item.dir) {
                if (mode === "files")
                    return navigate(item.path);
                // A folder picked from All opens in the Files tab.
                cwd = item.path;
                return show("files");
            } else {
                Quickshell.execDetached(["xdg-open", item.path]);
            }
            break;
        case "clip":
            if (paste)
                pasteClip(item);
            else
                Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", item.id]);
            break;
        case "glyph":
            history.glyphs[item.char] = (history.glyphs[item.char] ?? 0) + 1;
            history.glyphsChanged();
            historyFile.writeAdapter();
            paste ? typeText(item.char) : copyText(item.char);
            break;
        case "calc":
            paste ? typeText(item.value) : copyText(item.value);
            break;
        case "link":
            Quickshell.execDetached(["xdg-open", item.url]);
            break;
        case "cmd":
            return runCommand(item.cmd, false);
        case "keys":
            keybinds.open = true;
            break;
        default:
            history.counts[item.id] = (history.counts[item.id] ?? 0) + 1;
            history.countsChanged();
            historyFile.writeAdapter();
            item.execute();
        }
        open = false;
    }

    onOpenChanged: {
        if (!open)
            Quickshell.execDetached(["rm", "-rf", previewDir]);
    }

    onShowHiddenChanged: list.currentIndex = 0
    onSearchKeyChanged: {
        searchPending = searchTerm !== "";
        searchDebounce.restart();
    }

    Timer {
        id: searchDebounce
        interval: 120
        onTriggered: root.startSearch()
    }

    IpcHandler {
        target: "launcher"

        function search(): void {
            root.toggle("all");
        }
        function toggle(): void {
            root.toggle("apps");
        }
        function clipboard(): void {
            root.toggle("clipboard");
        }
        function files(): void {
            root.toggle("files");
        }
        function emoji(): void {
            root.toggle("emoji");
        }
        function show(): void {
            root.show("apps");
        }
        function hide(): void {
            root.open = false;
        }
    }

    FileView {
        id: historyFile
        path: Quickshell.statePath("launcher-history.json")
        watchChanges: false
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: history
            property var counts: ({})
            property var glyphs: ({})
        }
    }

    // Names on $PATH, so the All tab can offer to run a typed command.
    Process {
        running: true
        command: ["sh", "-c", 'IFS=:; for d in $PATH; do ls -1 "$d" 2>/dev/null; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const names = {};
                for (const name of text.split("\n"))
                    if (name)
                        names[name] = true;
                root.executables = names;
            }
        }
    }

    // Generated from the system's Unicode/CLDR data.
    FileView {
        path: Quickshell.shellPath("data/glyphs.json")
        watchChanges: false
        onLoaded: root.glyphs = root.parseGlyphs(text())
    }

    Process {
        id: fileSearch

        property var args: []

        // The first output line echoes the search key, so stale results are ignored.
        command: ["sh", "-c", `printf '%s\\n' "$1"
fd --absolute-path --color never --max-results 3000 --exclude .git --exclude node_modules --exclude __pycache__ \${3:+--hidden} --print0 -- "$2" "$4" 2>/dev/null |
    xargs -0 -r stat -L --printf '%F\\t%s\\t%Y\\t%n\\n' -- 2>/dev/null`, "sh", ...args]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n");
                if (text.slice(0, nl) !== root.searchKey)
                    return;
                root.searchEntries = root.parseSearch(text.slice(nl + 1));
                root.searchPending = false;
            }
        }
    }

    Process {
        id: clipList
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.clipEntries = root.parseClips(text)
        }
    }

    Process {
        id: fileList
        // The first output line echoes the directory, so a late result from a previous one is ignored.
        command: ["sh", "-c", 'printf "%s\\n" "$1"; find -H "$1" -mindepth 1 -maxdepth 1 -printf "%Y\\t%s\\t%T@\\t%f\\n" 2>/dev/null', "sh", root.cwd]
        stdout: StdioCollector {
            onStreamFinished: {
                const nl = text.indexOf("\n");
                const dir = text.slice(0, nl);
                if (dir === root.cwd)
                    root.fileEntries = root.parseFiles(dir, text.slice(nl + 1));
            }
        }
    }

    // Loads what the preview pane shows for the selected clipboard entry or file.
    QtObject {
        id: preview

        property string key: ""
        property string text: ""
        property string imageSource: ""
        property string mime: ""
        property bool loading: false

        function load() {
            const item = root.open && root.wide ? root.current : null;
            const kind = root.kindOf(item);
            const newKey = kind === "clip" ? "clip:" + item.id : kind === "file" ? "file:" + item.path : "";
            if (newKey === key)
                return;
            key = newKey;
            text = "";
            imageSource = "";
            mime = "";
            loading = newKey !== "";
            if (newKey === "")
                return;
            if (kind === "file") {
                previewReader.args = [key, "file", item.path];
            } else if (item.image) {
                previewReader.args = [key, "image", item.id, `${root.previewDir}/${item.id}.${item.format}`];
            } else {
                previewReader.args = [key, "clip", item.id];
            }
            root.restart(previewReader);
        }
    }

    Timer {
        id: previewDebounce
        interval: 40
        onTriggered: preview.load()
    }

    Connections {
        target: root
        function onCurrentChanged() {
            previewDebounce.restart();
        }
        function onOpenChanged() {
            previewDebounce.restart();
        }
    }

    // Output: the request key, a mime type, then a body (text, a listing, or an image path).
    Process {
        id: previewReader

        property var args: []

        command: ["sh", "-c", `
key=$1 kind=$2
printf '%s\\n' "$key"
case $kind in
clip) echo text/plain; cliphist decode "$3" | head -c 4096 ;;
image)
    mkdir -p "$(dirname "$4")" && { [ -s "$4" ] || cliphist decode "$3" > "$4"; }
    echo image/clipboard; printf '%s' "$4" ;;
file)
    if [ -d "$3" ]; then
        echo inode/directory
        ls -A --group-directories-first -p -- "$3" 2>&1 | head -200
        exit
    fi
    mime=$(file -b -L --mime-type -- "$3")
    echo "$mime"
    case $mime in
    text/*|application/json|application/xml|application/javascript|application/x-*script|application/toml|application/yaml|inode/x-empty)
        head -c 4096 -- "$3" ;;
    esac ;;
esac`, "sh", ...args]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                if (lines[0] !== preview.key)
                    return;
                const mime = lines[1] ?? "";
                const body = lines.slice(2).join("\n");
                preview.mime = mime;
                preview.loading = false;
                if (mime === "image/clipboard")
                    preview.imageSource = "file://" + body;
                else if (mime.startsWith("image/"))
                    preview.imageSource = root.fileUrl(previewReader.args[2]);
                else
                    preview.text = body.length >= 4096 ? body + "…" : body;
            }
        }
    }

    component ActionButton: Rectangle {
        id: button

        property string icon
        property string label
        property string shortcut
        signal clicked

        implicitWidth: buttonRow.implicitWidth + 16
        implicitHeight: 26
        color: buttonHover.hovered ? Theme.active : "transparent"
        border.color: Theme.popupBorder
        border.width: 1

        Row {
            id: buttonRow
            anchors.centerIn: parent
            spacing: 6

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: button.icon
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Theme.fontPixelSize - 1
                text: button.label
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.shortcut !== ""
                color: Theme.textDim
                font.pixelSize: Theme.fontPixelSize - 2
                text: button.shortcut
            }
        }

        HoverHandler {
            id: buttonHover
        }
        TapHandler {
            onTapped: button.clicked()
        }
    }

    PanelWindow {
        id: window

        visible: root.open
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "quickshell-launcher"

        onVisibleChanged: if (visible)
            root.resetInput()

        Connections {
            target: root
            function onModeChanged() {
                root.resetInput();
            }
        }

        // Click outside the menu to dismiss.
        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Rectangle {
            id: frame

            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.2)
            width: root.wide ? 920 : 560
            height: column.implicitHeight + 24
            color: Theme.popup
            border.color: Theme.popupBorder
            border.width: 1

            // Swallow clicks so they don't reach the dismiss area.
            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: column

                x: 12
                y: 12
                width: parent.width - 24
                spacing: 8

                Item {
                    width: parent.width
                    height: Theme.barHeight

                    Icon {
                        id: searchIcon
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 4
                        text: root.mode === "files" ? Icons.folderOpen : Icons.search
                        color: Theme.textDim
                    }

                    BarText {
                        id: pathLabel

                        anchors.left: searchIcon.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.mode === "files"
                        width: visible ? Math.min(pathMetrics.advanceWidth + 1, 320) : 0
                        elide: Text.ElideLeft
                        color: pathHover.hovered ? Theme.text : Theme.textDim
                        font.pixelSize: Theme.fontPixelSize + 1
                        text: root.cwd === "/" ? "/" : root.prettyPath(root.cwd) + "/"

                        TextMetrics {
                            id: pathMetrics
                            font: pathLabel.font
                            text: pathLabel.text
                        }
                        HoverHandler {
                            id: pathHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: root.navigate(root.parentOf(root.cwd))
                        }
                    }

                    TextInput {
                        id: search

                        anchors.left: pathLabel.visible ? pathLabel.right : searchIcon.right
                        anchors.leftMargin: pathLabel.visible ? 0 : 10
                        anchors.right: count.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        selectionColor: Theme.active
                        selectedTextColor: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontPixelSize + 1
                        clip: true
                        focus: true

                        onTextChanged: {
                            if (root.mode === "files" && root.handleFileQuery(text))
                                return;
                            root.query = text;
                            list.currentIndex = 0;
                        }

                        BarText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: ({
                                    clipboard: "Search clipboard history…",
                                    files: "",
                                    emoji: "Search emoji…",
                                    all: "Search everything…",
                                    apps: "Search applications…"
                                })[root.mode]
                            color: Theme.textDim
                            font.pixelSize: search.font.pixelSize
                        }

                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier;
                            const shift = event.modifiers & Qt.ShiftModifier;
                            const alt = event.modifiers & Qt.AltModifier;
                            const files = root.mode === "files";
                            const kind = root.kindOf(root.current);
                            const fileItem = files || kind === "file";
                            const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                            if (event.key === Qt.Key_Escape) {
                                root.open = false;
                            } else if (kind === "cmd" && ctrl && enter) {
                                root.runCommand(root.current.cmd, true);
                            } else if (fileItem && (ctrl && (enter || event.key === Qt.Key_T))) {
                                root.openInTerminal(root.current);
                            } else if (fileItem && ctrl && (event.key === Qt.Key_O || event.key === Qt.Key_E)) {
                                root.openInFileManager(root.current);
                            } else if (files && ctrl && event.key === Qt.Key_H) {
                                root.showHidden = !root.showHidden;
                            } else if (files && ((event.key === Qt.Key_Backspace && search.text === "") || (event.key === Qt.Key_Left && search.cursorPosition === 0 && search.selectedText === ""))) {
                                if (root.cwd !== "/")
                                    root.navigate(root.parentOf(root.cwd));
                            } else if (files && event.key === Qt.Key_Right && search.cursorPosition === search.text.length && (root.current?.dir ?? false)) {
                                root.navigate(root.current.path);
                            } else if (enter) {
                                root.activate(root.current, shift);
                            } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                                root.cycleMode(event.key === Qt.Key_Backtab ? -1 : 1);
                            } else if (shift && event.key === Qt.Key_Delete) {
                                root.deleteClip(root.current);
                            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_N)) || (alt && event.key === Qt.Key_J)) {
                                list.incrementCurrentIndex();
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_K || event.key === Qt.Key_P)) || (alt && event.key === Qt.Key_K)) {
                                list.decrementCurrentIndex();
                            } else if (event.key === Qt.Key_PageDown) {
                                list.currentIndex = Math.min(list.count - 1, list.currentIndex + 8);
                            } else if (event.key === Qt.Key_PageUp) {
                                list.currentIndex = Math.max(0, list.currentIndex - 8);
                            } else {
                                return;
                            }
                            event.accepted = true;
                        }
                    }

                    BarText {
                        id: count
                        anchors.right: tabs.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.deepSearch && root.searchPending ? "…" : root.results.length
                        color: Theme.textDim
                    }

                    Row {
                        id: tabs
                        anchors.right: parent.right
                        height: parent.height

                        Repeater {
                            model: root.modes

                            Module {
                                required property var modelData
                                text: modelData.label
                                padding: Theme.tagPadding
                                background: root.mode === modelData.mode ? Theme.active : "transparent"
                                color: root.mode === modelData.mode ? Theme.text : Theme.textDim
                                onClicked: root.show(modelData.mode)
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.popupBorder
                }

                Item {
                    width: parent.width
                    height: (root.wide ? 10 : Math.max(1, Math.min(list.count, 10))) * list.rowHeight

                    BarText {
                        width: list.width
                        height: Theme.barHeight
                        visible: list.count === 0
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textDim
                        text: {
                            if (root.deepSearch)
                                return root.searchTerm === "" ? `Search everything below ${root.prettyPath(root.cwd)}` : root.searchPending ? "Searching…" : "No matches";
                            if (root.q !== "")
                                return "No matches";
                            return ({
                                    clipboard: "Clipboard history is empty",
                                    files: "Empty folder",
                                    emoji: "Loading…",
                                    apps: "No applications",
                                    all: "No applications"
                                })[root.mode];
                        }
                    }

                    ListView {
                        id: list

                        readonly property int rowHeight: 36

                        width: root.wide ? parent.width - previewPane.width - 13 : parent.width
                        height: parent.height
                        clip: true
                        model: root.results
                        boundsBehavior: Flickable.StopAtBounds
                        highlightMoveDuration: 0
                        keyNavigationWraps: true

                        delegate: Item {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool selected: ListView.isCurrentItem
                            readonly property var item: modelData
                            readonly property string kind: root.kindOf(item)
                            readonly property string section: root.sectionOf(item)
                            readonly property bool showHeader: section !== "" && (index === 0 || root.sectionOf(root.results[index - 1]) !== section)
                            readonly property bool pathDetail: kind === "file" && (root.deepSearch || root.mode === "all" || root.parentOf(item.path ?? "") !== root.cwd)

                            width: list.width
                            height: body.height + (showHeader ? 26 : 0)

                            BarText {
                                visible: row.showHeader
                                x: 12
                                height: 26
                                verticalAlignment: Text.AlignBottom
                                bottomPadding: 5
                                color: Theme.textDim
                                font.pixelSize: Theme.fontPixelSize - 2
                                font.bold: true
                                text: row.section
                            }

                            Rectangle {
                                id: body

                                y: row.showHeader ? 26 : 0
                                width: parent.width
                                height: list.rowHeight
                                color: row.selected ? Theme.active : hover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                                Rectangle {
                                    visible: row.selected
                                    width: 2
                                    height: parent.height
                                    color: Theme.text
                                }

                                Image {
                                    id: icon

                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    sourceSize: Qt.size(44, 44)
                                    asynchronous: true
                                    source: row.kind === "app" ? Quickshell.iconPath(row.item.icon, true) : ""
                                }

                                // Emoji, and Nerd Font brand glyphs for quicklinks.
                                BarText {
                                    id: glyph
                                    anchors.centerIn: icon
                                    visible: text !== ""
                                    font.pixelSize: row.kind === "glyph" ? 20 : 17
                                    text: (row.kind === "glyph" ? row.item.char : row.kind === "link" ? row.item.glyph : "") ?? ""
                                }

                                Icon {
                                    anchors.centerIn: icon
                                    visible: icon.status !== Image.Ready && !glyph.visible
                                    text: {
                                        const item = row.item;
                                        switch (row.kind) {
                                        case "file":
                                            return root.fileGlyph(item);
                                        case "clip":
                                            return item.image ? Icons.image : Icons.text;
                                        case "calc":
                                            return Icons.calculator;
                                        case "cmd":
                                            return Icons.terminal;
                                        case "keys":
                                            return Icons.keyboard;
                                        default:
                                            return Icons.appFallback;
                                        }
                                    }
                                    color: (row.kind === "file" && row.item.dir) || row.kind === "calc" || row.kind === "cmd" || row.kind === "keys" ? Theme.text : Theme.textDim
                                }

                                BarText {
                                    id: name

                                    anchors.left: icon.right
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, parent.width - 60)
                                    elide: Text.ElideRight
                                    textFormat: Text.StyledText
                                    text: {
                                        const item = row.item;
                                        switch (row.kind) {
                                        case "file":
                                            return root.highlight(item.name, root.deepSearch ? root.searchTerm : root.q) + (item.dir ? "/" : "");
                                        case "clip":
                                            return item.image ? "Image" : root.highlight((item.text ?? "").replace(/\s+/g, " "), root.q, true);
                                        case "app":
                                        case "glyph":
                                            return root.highlight(item.name, root.q);
                                        default:
                                            return root.escapeHtml(item.name ?? "");
                                        }
                                    }
                                }

                                BarText {
                                    anchors.left: name.right
                                    anchors.leftMargin: 10
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: row.kind === "file" ? Text.AlignRight : Text.AlignLeft
                                    elide: row.pathDetail ? Text.ElideLeft : Text.ElideRight
                                    color: Theme.textDim
                                    font.pixelSize: Theme.fontPixelSize - 1
                                    text: {
                                        const item = row.item;
                                        switch (row.kind) {
                                        case "file":
                                            return row.pathDetail ? root.relativeDir(item) : item.dir ? "" : root.humanSize(item.size);
                                        case "clip":
                                            return item.image ? `${item.format} · ${item.dims} · ${item.size}` : "";
                                        case "glyph":
                                            return item.keywords || root.codepoints(item.char);
                                        case "app":
                                            return item.genericName || item.comment;
                                        default:
                                            return item.detail ?? "";
                                        }
                                    }
                                }

                                HoverHandler {
                                    id: hover
                                }
                                TapHandler {
                                    onTapped: list.currentIndex = row.index
                                    onDoubleTapped: root.activate(row.item)
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.wide
                        x: list.width + 6
                        width: 1
                        height: parent.height
                        color: Theme.popupBorder
                    }

                    Item {
                        id: previewPane

                        readonly property var item: root.current
                        readonly property string kind: root.kindOf(item)
                        readonly property var info: root.infoFor(item)
                        readonly property bool showsImage: preview.imageSource !== "" || (kind === "clip" && (item?.image ?? false))
                        readonly property bool fileMode: kind === "file"

                        visible: root.wide
                        anchors.right: parent.right
                        width: 360
                        height: parent.height

                        Item {
                            id: previewBody
                            anchors.top: parent.top
                            width: parent.width
                            height: parent.height - previewFooter.height - 10
                        }

                        Image {
                            anchors.fill: previewBody
                            visible: previewPane.showsImage
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            smooth: true
                            mipmap: true
                            sourceSize.width: width * 2
                            source: preview.imageSource

                            BarText {
                                anchors.centerIn: parent
                                visible: parent.status !== Image.Ready
                                color: Theme.textDim
                                text: parent.status === Image.Error ? "Can't preview this image" : "Loading…"
                            }
                        }

                        Text {
                            anchors.fill: previewBody
                            visible: !previewPane.showsImage && preview.text !== ""
                            text: preview.text
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            elide: Text.ElideRight
                            clip: true
                            color: preview.mime === "inode/directory" ? Theme.textDim : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontPixelSize - 1
                            lineHeight: 1.15
                        }

                        // Files with nothing to show: a large type glyph instead of an empty pane.
                        Column {
                            anchors.centerIn: previewBody
                            visible: previewPane.fileMode && !previewPane.showsImage && preview.text === "" && previewPane.item !== null
                            spacing: 10

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                font.pixelSize: 48
                                color: Theme.textDim
                                text: previewPane.item ? root.fileGlyph(previewPane.item) : ""
                            }
                            BarText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: Theme.textDim
                                text: preview.loading ? "" : preview.mime === "inode/directory" ? "Empty folder" : "No preview"
                            }
                        }

                        Column {
                            anchors.centerIn: previewBody
                            width: previewBody.width - 24
                            visible: previewPane.info !== null
                            spacing: 10

                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: (previewPane.info?.image ?? "") !== ""
                                width: 64
                                height: 64
                                sourceSize: Qt.size(128, 128)
                                asynchronous: true
                                source: previewPane.info?.image ?? ""
                            }
                            BarText {
                                width: parent.width
                                visible: text !== ""
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WrapAnywhere
                                font.pixelSize: previewPane.info?.glyphSize ?? 48
                                text: previewPane.info?.glyph ?? ""
                            }
                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: text !== ""
                                font.pixelSize: 48
                                color: Theme.textDim
                                text: previewPane.info?.icon ?? ""
                            }
                            BarText {
                                width: parent.width
                                visible: text !== ""
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                font.pixelSize: Theme.fontPixelSize + 3
                                font.bold: true
                                text: previewPane.info?.title ?? ""
                            }
                            BarText {
                                width: parent.width
                                visible: text !== ""
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                maximumLineCount: 6
                                elide: Text.ElideRight
                                color: Theme.textDim
                                text: previewPane.info?.subtitle ?? ""
                            }
                        }

                        Column {
                            id: previewFooter

                            anchors.bottom: parent.bottom
                            width: parent.width
                            spacing: 8

                            BarText {
                                width: parent.width
                                elide: Text.ElideRight
                                color: Theme.textDim
                                font.pixelSize: Theme.fontPixelSize - 1
                                text: {
                                    const item = previewPane.item;
                                    if (!item)
                                        return "";
                                    if (previewPane.info)
                                        return previewPane.info.footer;
                                    if (previewPane.kind === "clip") {
                                        if (item.image)
                                            return `${item.format.toUpperCase()} · ${item.dims} · ${item.size}`;
                                        const body = preview.text.replace(/\n$/, "");
                                        const lines = body.split("\n").length;
                                        return `${body.length} chars · ${lines} line${lines === 1 ? "" : "s"}`;
                                    }
                                    const modified = Qt.formatDateTime(new Date(item.mtime * 1000), "yyyy-MM-dd HH:mm");
                                    if (item.dir) {
                                        const n = preview.text === "" ? 0 : preview.text.replace(/\n$/, "").split("\n").length;
                                        return `${preview.loading ? "…" : n === 200 ? "200+ items" : `${n} item${n === 1 ? "" : "s"}`} · ${modified}`;
                                    }
                                    return [preview.mime, root.humanSize(item.size), modified].filter(Boolean).join(" · ");
                                }
                            }

                            Row {
                                visible: previewPane.fileMode
                                spacing: 6

                                ActionButton {
                                    icon: Icons.folderOpen
                                    label: "Files"
                                    shortcut: "^O"
                                    onClicked: root.openInFileManager(root.current)
                                }
                                ActionButton {
                                    icon: Icons.terminal
                                    label: "Terminal"
                                    shortcut: "^T"
                                    onClicked: root.openInTerminal(root.current)
                                }
                                ActionButton {
                                    visible: root.mode === "files"
                                    icon: Icons.eyeOff
                                    label: root.showHidden ? "Hide dotfiles" : "Dotfiles"
                                    shortcut: "^H"
                                    onClicked: root.showHidden = !root.showHidden
                                }
                            }
                        }
                    }
                }

                BarText {
                    width: parent.width
                    elide: Text.ElideRight
                    color: Theme.textDim
                    font.pixelSize: Theme.fontPixelSize - 2
                    text: ({
                            files: "Enter open  ·  Shift+Enter paste path  ·  ← up  ·  → into folder  ·  ~ or / jump  ·  ' search subfolders  ·  Ctrl+Tab switch mode",
                            clipboard: "Enter copy  ·  Shift+Enter paste  ·  Shift+Del remove  ·  Ctrl+Tab switch mode",
                            emoji: "Enter copy  ·  Shift+Enter type  ·  Ctrl+Tab switch mode",
                            apps: "g / gh / yt <query> search Google / GitHub / YouTube  ·  type math to calculate",
                            all: "Enter open  ·  Shift+Enter paste  ·  Ctrl+Enter in terminal  ·  ! run a command  ·  g / gh / yt web search  ·  Ctrl+Tab switch mode"
                        })[root.mode]
                }
            }
        }
    }
}
