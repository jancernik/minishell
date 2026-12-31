.pragma library

// The width of a readout that shows only a level beside a wide row of devices.
const levelWidth = 330;
// Up to this width, the level is as wide as the devices, so opening the other
// part only makes the panel taller.
const sharedWidth = 400;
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
    const across = width => (width - 2 * sizes.padding - (columns - 1) * sizes.gap) / columns;
    const named = Math.max(narrowestCell, Math.min(widestCell, longest + sizes.inset));
    const cell = Math.min(across(available), Math.max(across(levelWidth), named));
    return {
        columns,
        rows,
        cell,
        width: columns * cell + (columns - 1) * sizes.gap + 2 * sizes.padding,
        height: rows * sizes.cell + (rows - 1) * sizes.gap
    };
}

function levelPanelWidth(devicesWidth, available) {
    return Math.min(available, devicesWidth <= sharedWidth ? devicesWidth : levelWidth);
}

function position(index, layout, sizes) {
    return {
        x: index % layout.columns * (layout.cell + sizes.gap),
        y: Math.floor(index / layout.columns) * (sizes.cell + sizes.gap)
    };
}
