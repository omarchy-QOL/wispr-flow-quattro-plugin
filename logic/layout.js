.pragma library

// Pure helpers for the bar layout and file URLs.

function entryId(entry) {
    if (typeof entry === "string")
        return entry;
    return entry && entry.id !== undefined ? String(entry.id) : "";
}

// Quattro layouts grow regions over time (centerBegin, centerEnd, tray), so
// scan every array instead of a fixed list.
function regionOf(layout, moduleName) {
    for (const region in layout) {
        const entries = layout[region];
        if (Array.isArray(entries) && entries.some(entry => entryId(entry) === moduleName))
            return region;
    }
    return "center";
}

function localPath(url) {
    const value = String(url);
    return decodeURIComponent(value.startsWith("file://") ? value.substring(7) : value);
}
