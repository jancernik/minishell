.pragma library

// Whether two lists hold the same items in the same order. Views replace a
// list only when this is false, so they never rebuild rows needlessly.
function same(left, right) {
    return left.length === right.length && left.every((item, index) => item === right[index]);
}

// `owners` with `owner` present exactly once, or absent when `on` is false.
function withOwner(owners, owner, on) {
    const others = owners.filter(name => name !== owner);
    return on ? others.concat([owner]) : others;
}
