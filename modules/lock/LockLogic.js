.pragma library

// Input right after locking comes from someone who is still leaving.
const quietAfterLock = 5000;
// Between two face checks, so that one restless hand does not use up every attempt.
const quietAfterCheck = 1000;
// Faces that were not recognized before only the password opens this lock.
const faceAttempts = 5;
// How long a face that was right still counts, so that it opens nothing for the next person.
const recognizedFor = 10000;
// A clock that jumped this far means that the computer slept.
const sleepGap = 10000;

// Whether input at `now` starts a face check. `asked` is set for a request, such as Enter
// without a password. `state` has `enabled`, `looking`, `refused` (the faces not
// recognized so far), `typed` (whether a password is begun), `checked` (whether there was a
// check already) and `lastInput`.
function startsFaceCheck(state, now, asked) {
    if (!state.enabled || state.looking || state.typed || state.refused >= faceAttempts)
        return false;
    return asked || now - state.lastInput >= (state.checked ? quietAfterCheck : quietAfterLock);
}

// Whether a face that was right at `since`, or never with 0, still opens the lock at `now`.
function stillRecognized(since, now) {
    return since > 0 && now >= since && now - since < recognizedFor;
}

// What the lock has to say, or nothing. Words from the login rules come first, since they
// explain what the lock cannot know, such as an account that is blocked for some minutes.
function notice(state) {
    if (state.prompt)
        return state.prompt;
    if (state.message)
        return state.message;
    if (state.broken)
        return "The password could not be checked";
    return state.refused ? "Wrong password" : "";
}

// Whether any keyboard in `hyprctl devices -j` has Caps Lock on.
function capsLock(text) {
    try {
        return JSON.parse(text).keyboards.some(keyboard => keyboard.capsLock === true);
    } catch (error) {
        return false;
    }
}
