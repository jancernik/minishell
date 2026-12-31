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

// The size of a copy `across` pixels wide in the proportions of a screen. A
// surface can be without a width while it is mapped anew, and an image cut to
// such a shape would take terabytes, so a shape no screen has gives 16:9.
function copySize(across, screenWidth, screenHeight) {
    const ratio = screenHeight / screenWidth;
    const plausible = screenWidth > 0 && ratio >= 0.2 && ratio <= 5;
    return {
        width: across,
        height: Math.round(across * (plausible ? ratio : 9 / 16))
    };
}
