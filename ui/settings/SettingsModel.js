.pragma library

// Arranges schema settings into the sections and cards the settings window
// shows. Settings come from Config.settings and pages from Config.pages.

// Settings placed in one section, by `order` and then schema order.
function inSection(settings, pageId, sectionId) {
    const placed = [];
    settings.forEach((setting, index) => {
        if (setting.page === pageId && setting.section === sectionId)
            placed.push({
                setting,
                index
            });
    });
    placed.sort((left, right) => left.setting.order - right.setting.order || left.index - right.index);
    return placed.map(entry => entry.setting);
}

// Settings with the same `card` share a card; any other setting gets its own.
function cardsFor(rows) {
    const cards = [];
    const cardsByKey = new Map();
    for (const setting of rows) {
        const key = setting.card || setting.path;
        let card = cardsByKey.get(key);
        if (!card) {
            card = {
                id: key,
                rows: []
            };
            cardsByKey.set(key, card);
            cards.push(card);
        }
        card.rows.push(setting);
    }
    return cards;
}

function section(id, title, layout, rows, collection = null) {
    return {
        id,
        title,
        layout,
        rows,
        collection,
        cards: cardsFor(rows)
    };
}

function pageSections(pages, settings, pageId) {
    const page = pages.find(candidate => candidate.id === pageId);
    if (!page)
        return [];
    const sections = page.sections.map(entry => {
        const rows = inSection(settings, page.id, entry.id);
        return section(page.id + "/" + entry.id, entry.title, entry.layout, rows, entry.collection);
    });
    return sections.filter(entry => entry.rows.length > 0 || entry.collection);
}

function words(query) {
    return String(query).trim().toLowerCase().split(/\s+/).filter(word => word !== "");
}

function matches(setting, page, sectionEntry, queryWords) {
    const own = [setting.title, setting.group, setting.keywords, setting.path];
    const haystack = own.concat([sectionEntry.title, page.title]).join(" ").toLowerCase();
    return queryWords.every(word => haystack.indexOf(word) >= 0);
}

// Entries that the user names match as a whole, by what their fields are called.
function collectionMatches(collection, page, sectionEntry, queryWords) {
    const titles = collection.fields.map(field => field.title);
    const haystack = titles.concat([collection.title, sectionEntry.title, page.title]).join(" ").toLowerCase();
    return queryWords.every(word => haystack.indexOf(word) >= 0);
}

// True when `setting` is a dependency of `child` in the same card.
function isParent(setting, child) {
    const sameCard = child.card !== "" && child.card === setting.card;
    return sameCard && child.dependsOn.indexOf(setting.path) >= 0;
}

// Matching settings grouped as "Page · Section", shown as plain rows. A
// dependent match brings the rows it depends on in its card, for context.
// `counts` holds the number of matches per page id.
function search(pages, settings, query) {
    const queryWords = words(query);
    const result = {
        sections: [],
        counts: {},
        total: 0
    };
    if (queryWords.length === 0)
        return result;

    for (const page of pages) {
        result.counts[page.id] = 0;
        for (const entry of page.sections) {
            const collection = entry.collection;
            if (collection && collectionMatches(collection, page, entry, queryWords)) {
                const title = page.title + " · " + entry.title;
                result.counts[page.id]++;
                result.total++;
                result.sections.push(section(page.id + "/" + entry.id, title, entry.layout, [], collection));
                continue;
            }
            const rows = inSection(settings, page.id, entry.id);
            const hits = rows.filter(setting => matches(setting, page, entry, queryWords));
            if (hits.length === 0)
                continue;
            const isParentOfHit = setting => hits.some(hit => isParent(setting, hit));
            const shown = rows.filter(setting => hits.indexOf(setting) >= 0 || isParentOfHit(setting));
            result.counts[page.id] += hits.length;
            result.total += hits.length;
            result.sections.push(section(page.id + "/" + entry.id, page.title + " · " + entry.title, "rows", shown));
        }
    }
    return result;
}

// True when the setting has no dependencies or any of them is on.
function dependencyMet(setting, valueOf) {
    return setting.dependsOn.length === 0 || setting.dependsOn.some(path => valueOf(path) === true);
}
