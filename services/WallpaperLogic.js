.pragma library

// Maps each monitor's name to the image file behind its windows, from the answer
// of `awww query --json`. A monitor that shows a plain color is left out.
function images(answer) {
    const found = {};
    for (const outputs of Object.values(answer ?? {})) {
        for (const output of Array.isArray(outputs) ? outputs : []) {
            const image = output?.displaying?.image;
            if (output?.name && typeof image === "string" && image.startsWith("/"))
                found[output.name] = image;
        }
    }
    return found;
}
