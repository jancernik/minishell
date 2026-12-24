.pragma library

// Brings a ListModel to `entries` (objects with a unique `key`) with the
// fewest removes, moves and inserts, so a ListView animates each change as
// it happened: only the rows that changed place move. Entries that stay
// update their other fields in place. Returns the keys of the moved rows.
function sync(model, entries) {
    const moved = [];
    const position = new Map(entries.map((entry, index) => [entry.key, index]));
    for (let index = model.count - 1; index >= 0; --index) {
        if (!position.has(model.get(index).key))
            model.remove(index);
    }

    const current = [];
    for (let index = 0; index < model.count; ++index)
        current.push(model.get(index).key);
    const staying = steady(current.map(key => position.get(key)));
    const order = current.slice().sort((a, b) => position.get(a) - position.get(b));
    for (let rank = 0; rank < order.length; ++rank) {
        const key = order[rank];
        if (staying.has(position.get(key)))
            continue;
        const from = current.indexOf(key);
        current.splice(from, 1);
        const to = rank === 0 ? 0 : current.indexOf(order[rank - 1]) + 1;
        current.splice(to, 0, key);
        if (from !== to) {
            model.move(from, to, 1);
            moved.push(key);
        }
    }

    for (let index = 0; index < entries.length; ++index) {
        const entry = entries[index];
        if (index >= model.count || model.get(index).key !== entry.key) {
            model.insert(index, entry);
            continue;
        }
        const row = model.get(index);
        for (const name in entry) {
            if (name !== "key" && row[name] !== entry[name])
                model.setProperty(index, name, entry[name]);
        }
    }
    return moved;
}

// The values of the longest increasing subsequence: the rows that keep
// their relative order and so need not move.
function steady(values) {
    const tails = [];
    const previous = new Array(values.length).fill(-1);
    for (let index = 0; index < values.length; ++index) {
        let low = 0;
        let high = tails.length;
        while (low < high) {
            const middle = (low + high) >> 1;
            if (values[tails[middle]] < values[index])
                low = middle + 1;
            else
                high = middle;
        }
        if (low > 0)
            previous[index] = tails[low - 1];
        tails[low] = index;
    }
    const result = new Set();
    for (let index = tails.length ? tails[tails.length - 1] : -1; index >= 0; index = previous[index])
        result.add(values[index]);
    return result;
}
