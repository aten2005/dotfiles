.pragma library

// Turns mango's bind lines into grouped, human-readable rows for the keybinds popup.

const GROUP_ORDER = ["Apps", "Windows", "Tags & monitors", "Layout", "Session", "Mouse & touchpad"];
const MOD_ORDER = ["super", "ctrl", "alt", "shift"];
const ARROWS = {
    left: "←",
    right: "→",
    up: "↑",
    down: "↓"
};
const KEY_NAMES = {
    return: "Enter",
    space: "Space",
    period: ".",
    comma: ",",
    slash: "/",
    backslash: "\\",
    minus: "-",
    equal: "=",
    tab: "Tab",
    escape: "Esc",
    print: "PrtSc",
    delete: "Del",
    btn_left: "Left click",
    btn_right: "Right click",
    btn_middle: "Middle click"
};

function keyLabel(key) {
    const lower = key.toLowerCase();
    if (ARROWS[lower])
        return ARROWS[lower];
    // Keycodes 10–19 are the number row (1…9, 0).
    const code = lower.match(/^code:(\d+)$/);
    if (code) {
        const n = Number(code[1]);
        return n >= 10 && n <= 19 ? String((n - 9) % 10) : key;
    }
    if (KEY_NAMES[lower])
        return KEY_NAMES[lower];
    return key.length === 1 ? key.toUpperCase() : key.replace(/^XF86/, "");
}

function modLabels(mods) {
    const set = mods.toLowerCase().split("+").map(m => m.trim());
    return MOD_ORDER.filter(m => set.includes(m)).map(m => m[0].toUpperCase() + m.slice(1));
}

function describeCommand(cmd) {
    const ipc = cmd.match(/^qs ipc call (\w+) (\w+)/);
    if (ipc && ipc[1] === "launcher")
        return "Launcher: " + ({
                search: "search everything",
                toggle: "apps"
            }[ipc[2]] ?? ipc[2]);
    if (ipc && ipc[1] === "notifications")
        return ({
                clear: "Hide notification popups",
                dismissAll: "Dismiss all notifications",
                toggleDnd: "Toggle do not disturb"
            }[ipc[2]] ?? "Notifications: " + ipc[2]);
    if (ipc && ipc[1] === "lock")
        return "Lock screen";
    if (ipc && ipc[1] === "idle")
        return "Toggle keep awake";
    if (ipc && ipc[1] === "media")
        return ({
                playPause: "Play or pause media",
                next: "Next track",
                previous: "Previous track"
            }[ipc[2]] ?? "Media: " + ipc[2]);
    if (ipc && ipc[1] === "panel")
        return "Toggle control center";
    if (ipc && ipc[1] === "keybinds")
        return "Show keybinds";
    if (/^kitty\s*$/.test(cmd))
        return "Terminal";
    if (/\bslurp\b/.test(cmd))
        return "Screenshot a region" + (/wl-copy/.test(cmd) ? " to the clipboard" : "");
    return null;
}

// `many` describes a folded row (e.g. Super+1…9), so the varying direction or number is left out.
function describe(action, args, many) {
    const a = args.split(",").map(s => s.trim());
    const dir = !many && ARROWS[a[0]] ? " " + a[0] : "";
    switch (action) {
    case "spawn":
    case "spawn_shell":
        return describeCommand(args) ?? args;
    case "reload_config":
        return "Reload mango config";
    case "quit":
        return "Quit mango";
    case "killclient":
        return "Close window";
    case "toggleworkspaceoverview":
        return "Workspace overview";
    case "enterworkspaceoverview":
        return "Open workspace overview";
    case "leaveworkspaceoverview":
        return "Close workspace overview";
    case "overcircle":
        return a[0] === "prev" ? "Cycle windows backwards" : "Cycle windows";
    case "focusdir":
        return "Focus window" + dir;
    case "move_client":
        return "Move window" + dir;
    case "scroller_stack":
        return "Stack window" + dir;
    case "focusmon":
        return "Focus monitor" + dir;
    case "tagmon":
        return "Send window to monitor" + dir;
    case "movewin":
        return "Move floating window";
    case "resizewin":
        return "Resize floating window";
    case "view":
        return many ? "Go to tag" : "Go to tag " + a[0];
    case "tag":
        return many ? "Move window to tag" : "Move window to tag " + a[0];
    case "tagsilent":
        return many ? "Send window to tag" : "Send window to tag " + a[0];
    case "toggleglobal":
        return "Show window on every tag";
    case "togglefloating":
        return "Toggle floating";
    case "togglemaximizescreen":
        return "Toggle maximized";
    case "togglefullscreen":
        return "Toggle fullscreen";
    case "togglefakefullscreen":
        return "Toggle fake fullscreen";
    case "minimized":
        return "Minimize window";
    case "restore_minimized":
        return "Restore minimized window";
    case "toggleoverlay":
        return "Keep window above others";
    case "toggle_scratchpad":
        return "Toggle scratchpad";
    case "toggle_named_scratchpad":
        return `Toggle ${a[0]} scratchpad`;
    case "set_proportion":
        return `Set width to ${Math.round(Number(a[0]) * 100)}%`;
    case "switch_proportion_preset":
        return "Cycle width presets";
    case "dwindle_toggle_split_direction":
        return "Toggle split direction";
    case "switch_layout":
        return "Next layout";
    case "setlayout":
        return `Switch to ${a[0]} layout`;
    case "incgaps":
        return Number(a[0]) > 0 ? "Increase gaps" : "Decrease gaps";
    case "togglegaps":
        return "Toggle gaps";
    case "moveresize":
        return a[0] === "curresize" ? "Resize window" : "Move window";
    case "viewtoleft_have_client":
    case "viewprev_have_client":
        return "Previous occupied tag";
    case "viewtoright_have_client":
    case "viewnext_have_client":
        return "Next occupied tag";
    default:
        return action.replace(/_/g, " ") + (args.replace(/,/g, "") ? " " + args : "");
    }
}

function groupOf(type, action) {
    if (type !== "bind")
        return "Mouse & touchpad";
    if (["spawn", "spawn_shell", "toggle_named_scratchpad"].includes(action))
        return "Apps";
    if (["reload_config", "quit"].includes(action))
        return "Session";
    if (/^(view|tag|focusmon|tagmon)|workspaceoverview$/.test(action))
        return "Tags & monitors";
    if (/proportion|scroller|dwindle|layout|gaps/.test(action))
        return "Layout";
    return "Windows";
}

// One entry per bind line; `prefix` is a chip shown before the key (e.g. "3-finger swipe").
function parseLine(line) {
    const m = line.trim().match(/^(bind[a-z]*|mousebind|axisbind|gesturebind)\s*=\s*(.*)$/);
    if (!m)
        return null;
    const type = m[1].startsWith("bind") ? "bind" : m[1];
    const f = m[2].split(",");
    let mods, key, rest, prefix = "";
    if (type === "gesturebind") {
        [mods, key] = f;
        prefix = `${f[2].trim()}-finger swipe`;
        rest = f.slice(3);
    } else {
        [mods, key] = f;
        if (type === "axisbind")
            prefix = "Scroll";
        rest = f.slice(2);
    }
    if (key === undefined || rest.length === 0)
        return null;
    return {
        type,
        mods: modLabels(mods),
        key: key.trim(),
        prefix,
        action: rest[0].trim(),
        args: rest.slice(1).join(",").trim()
    };
}

// Arrow quads and number rows that only differ in direction/number fold into one row.
function foldable(entries) {
    const keys = entries.map(e => e.key.toLowerCase());
    return entries.length > 1 && (keys.every(k => ARROWS[k]) || keys.every(k => /^code:1\d$|^\d$/.test(k)));
}

function foldedKey(entries) {
    const labels = entries.map(e => keyLabel(e.key));
    if (ARROWS[entries[0].key.toLowerCase()])
        return ["←", "→", "↑", "↓"].filter(a => labels.includes(a)).join(" ");
    const nums = labels.map(Number).sort((x, y) => x - y);
    return `${nums[0]}–${nums[nums.length - 1]}`;
}

function parse(text) {
    const entries = text.split("\n").map(parseLine).filter(Boolean);
    const buckets = new Map();
    for (const e of entries) {
        const id = [e.type, e.mods.join("+"), e.prefix, e.action, e.args.replace(/\b(left|right|up|down)\b/gi, "*").replace(/[+-]?\d+(\.\d+)?/g, "#")].join("|");
        if (!buckets.has(id))
            buckets.set(id, []);
        buckets.get(id).push(e);
    }
    const groups = {};
    for (const list of buckets.values()) {
        const rows = foldable(list) ? [{
                    entries: list,
                    key: foldedKey(list),
                    many: true
                }] : list.map(e => ({
                        entries: [e],
                        key: keyLabel(e.key),
                        many: false
                    }));
        for (const r of rows) {
            const e = r.entries[0];
            const desc = describe(e.action, e.args, r.many);
            const title = groupOf(e.type, e.action);
            (groups[title] = groups[title] ?? []).push({
                keys: [...e.mods, e.prefix, r.key].filter(Boolean),
                desc,
                raw: (e.action === "spawn" || e.action === "spawn_shell") && desc === e.args
            });
        }
    }
    return GROUP_ORDER.filter(t => groups[t]).map(title => ({
                title,
                rows: groups[title]
            }));
}

function filter(groups, q) {
    if (q === "")
        return groups;
    const words = q.split(/\s+/);
    return groups.map(g => ({
                title: g.title,
                rows: g.rows.filter(r => {
                    const hay = `${g.title} ${r.desc} ${r.keys.join(" ")}`.toLowerCase();
                    return words.every(w => hay.includes(w));
                })
            })).filter(g => g.rows.length > 0);
}

// Greedy masonry: each group goes to the currently shortest column.
function columns(groups, n) {
    const cols = Array.from({
        length: n
    }, () => ({
                height: 0,
                groups: []
            }));
    for (const g of groups) {
        const col = cols.reduce((a, b) => b.height < a.height ? b : a);
        col.groups.push(g);
        col.height += g.rows.length + 2;
    }
    return cols.map(c => c.groups);
}
