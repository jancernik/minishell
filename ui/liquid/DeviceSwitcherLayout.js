.pragma library

const narrowestCell = 140;
const widestCell = 216;

// Places `count` devices in cells of one size, wide enough for a name of
// `longest` pixels up to a limit. Up to four share a row. More are split evenly,
// and a screen with `available` pixels gets no more than fit. `sizes` holds the
// `cell` height, the `gap` between cells, the panel's `padding` and the `inset`
// of a name in its cell.
function devices(count, longest, available, sizes) {
    const room = available - 2 * sizes.padding + sizes.gap;
    const fitting = Math.max(1, Math.floor(room / (narrowestCell + sizes.gap)));
    const wanted = count <= 4 ? count : Math.min(4, Math.ceil(count / 2));
    const columns = Math.max(1, Math.min(wanted, fitting));
    const rows = Math.max(1, Math.ceil(count / columns));
    const widest = (room - columns * sizes.gap) / columns;
    const cell = Math.min(widest, Math.max(narrowestCell, Math.min(widestCell, longest + sizes.inset)));
    return {
        columns,
        rows,
        cell,
        width: columns * cell + (columns - 1) * sizes.gap + 2 * sizes.padding,
        height: rows * sizes.cell + (rows - 1) * sizes.gap + 2 * sizes.padding
    };
}

function position(index, layout, sizes) {
    return {
        x: index % layout.columns * (layout.cell + sizes.gap),
        y: Math.floor(index / layout.columns) * (sizes.cell + sizes.gap)
    };
}
