import QtQuick
import QtTest
import "../liquid/PanelMotion.js" as PanelMotion

TestCase {
    id: testCase

    name: "PanelMotion"

    readonly property var curve: [0.22, 1, 0.36, 1, 1, 1]
    readonly property real frame: 1 / 120

    function closedPanel(pulls) {
        const m = PanelMotion.create();
        PanelMotion.place(m, 1244, 1316, 440, false);
        m.pulls = pulls === true;
        return m;
    }

    function open(m) {
        PanelMotion.aim(m, 1050, 1510, 440, true);
    }

    function close(m) {
        PanelMotion.aim(m, 1244, 1316, 0, false);
    }

    function outlined(m) {
        PanelMotion.outline(m, 24, 32, 15, false);
        return {
            start: m.start,
            end: m.end,
            depth: m.depth,
            corner: m.corner,
            join: m.join,
            wallJoin: m.wallJoin,
            content: m.content,
            pull: m.pull
        };
    }

    // Runs `frames` frames, or until the panel is still, and returns the outline after each.
    function run(m, frames) {
        const seen = [];
        for (let i = 0; i < frames && !m.done; ++i) {
            PanelMotion.step(m, frame, 1, curve);
            seen.push(outlined(m));
        }
        return seen;
    }

    // The largest change of `key` in one frame, and the largest change of that change.
    function roughness(seen, key) {
        let speed = 0;
        let jolt = 0;
        for (let i = 1; i < seen.length; ++i) {
            const now = seen[i][key] - seen[i - 1][key];
            speed = Math.max(speed, Math.abs(now));
            if (i > 1)
                jolt = Math.max(jolt, Math.abs(now - (seen[i - 1][key] - seen[i - 2][key])));
        }
        return {
            speed,
            jolt
        };
    }

    function test_openingArrivesExactlyAndClosingEndsHidden() {
        const m = closedPanel();
        open(m);
        run(m, 240);
        verify(m.done);
        compare([m.start, m.end, m.travel, m.content], [1050, 1510, 440, 1]);
        const shape = outlined(m);
        compare([shape.depth, shape.corner, shape.join], [440, 24, 32]);
        close(m);
        run(m, 240);
        verify(m.done);
        verify(outlined(m).depth < 0.1);
        compare(m.content, 0);
    }

    function test_everyPartOfTheOutlineMovesWithoutAJump() {
        const m = closedPanel(true);
        open(m);
        const seen = run(m, 240);
        close(m);
        const back = run(m, 240);
        for (const frames of [seen, back]) {
            verify(roughness(frames, "depth").jolt < 8, "depth");
            verify(roughness(frames, "start").jolt < 4, "side");
            verify(roughness(frames, "corner").speed < 3, "corner");
            verify(roughness(frames, "join").speed < 6, "join");
            verify(roughness(frames, "wallJoin").speed < 14, "wall join");
            verify(roughness(frames, "content").speed < 0.15, "content");
            verify(roughness(frames, "pull").speed < 0.5, "pull");
        }
    }

    function test_theWidthLeadsAndContentWaitsForRoom() {
        const m = closedPanel();
        open(m);
        for (const shape of run(m, 240)) {
            const width = (shape.end - shape.start) / 460;
            if (shape.depth > 5 && shape.depth < 400)
                verify(width > shape.depth / 440, "the sides lead the leading edge");
            if (width < 0.6)
                verify(shape.content < 0.01, "content waits for room");
        }
    }

    function test_openingBarelyOvershootsAndClosingDoesNot() {
        const m = closedPanel();
        open(m);
        const deepest = Math.max(...run(m, 240).map(shape => shape.depth));
        verify(deepest < 440 * 1.01);
        close(m);
        const depths = run(m, 240).map(shape => shape.depth);
        for (let i = 1; i < depths.length; ++i)
            verify(depths[i] <= depths[i - 1] + 0.001);
    }

    function test_reversalContinuesFromTheSamePlaceAndSpeed() {
        const m = closedPanel(true);
        open(m);
        const seen = run(m, 18);
        const speed = m.travelVelocity;
        verify(speed > 500);
        close(m);
        compare(m.travelVelocity, speed);
        seen.push(...run(m, 10));
        open(m);
        seen.push(...run(m, 240));
        verify(roughness(seen, "depth").jolt < 12);
        verify(roughness(seen, "content").speed < 0.15);
        compare(m.travel, 440);
    }

    function test_resizeTakesItsTimeAndKeepsTheRestingRadii() {
        const m = closedPanel();
        PanelMotion.place(m, 1050, 1510, 440, true);
        m.shiftX = 40;
        PanelMotion.resize(m, 1000, 1560, 620, 0.26);
        let frames = 0;
        while (!m.done && frames < 100) {
            PanelMotion.step(m, frame, 1, curve);
            const shape = outlined(m);
            compare([shape.corner, shape.join, shape.content], [24, 32, 1]);
            fuzzyCompare((m.shiftX) / 40, (m.start - 1000) / 50, 0.001);
            ++frames;
        }
        verify(frames >= 31 && frames <= 33, "260 ms at 120 Hz, got " + frames);
        compare([m.start, m.end, m.travel, m.shiftX], [1000, 1560, 620, 0]);
    }

    function test_closingDuringAResizeKeepsItsSpeed() {
        const m = closedPanel();
        PanelMotion.place(m, 1050, 1510, 440, true);
        PanelMotion.resize(m, 1050, 1510, 620, 0.26);
        for (let i = 0; i < 6; ++i)
            PanelMotion.step(m, frame, 1, curve);
        const before = m.travel;
        const speed = m.travelVelocity;
        verify(speed > 0);
        close(m);
        compare(m.travel, before);
        compare(m.travelVelocity, speed);
        run(m, 240);
        verify(outlined(m).depth < 0.1);
    }

    function test_theBarFollowsAndSettlesFlat() {
        const m = closedPanel(true);
        open(m);
        const down = run(m, 240).map(shape => shape.pull);
        verify(Math.max(...down) > 0.8 && Math.max(...down) <= 3);
        compare(m.pull, 0);
        close(m);
        const up = run(m, 240).map(shape => shape.pull);
        verify(Math.min(...up) < -0.8 && Math.min(...up) >= -3);
        compare(m.pull, 0);

        const free = closedPanel(false);
        open(free);
        verify(run(free, 240).every(shape => shape.pull === 0));
    }

    function test_theJoinAddsNothingToTheVisibleDepth() {
        for (const depth of [1, 8, 30, 54, 76, 200]) {
            const m = closedPanel();
            PanelMotion.place(m, 0, 264, depth, true);
            m.reference = 440;
            PanelMotion.outline(m, 24, 32, 15, false);
            // Where the smooth union of the edge and the panel crosses zero.
            const k = m.join;
            const a = m.depth;
            const b = m.depth - m.edgeDepth;
            const union = Math.max(k, Math.min(a, b)) - Math.hypot(Math.max(k - a, 0), Math.max(k - b, 0));
            fuzzyCompare(union, 0, 0.001);
        }
    }

    function test_zeroRadiiStayZero() {
        const m = closedPanel();
        open(m);
        while (!m.done) {
            PanelMotion.step(m, frame, 1, curve);
            PanelMotion.outline(m, 0, 0, 15, false);
            compare([m.corner, m.join, m.wallJoin], [0, 0, 0]);
            compare(m.edgeDepth, m.depth);
        }
    }

    function test_losingItsDurationFinishesAPanelAtOnce() {
        const m = closedPanel();
        open(m);
        run(m, 10);
        PanelMotion.step(m, frame, 0, curve);
        verify(m.done);
        compare(m.travel, 440);
        compare(m.content, 1);
        close(m);
        run(m, 5);
        PanelMotion.step(m, frame, 0, curve);
        verify(m.done);
        compare(outlined(m).depth, 0);
    }

    function test_theScaleStretchesTheSpringsInTime() {
        const quick = closedPanel();
        const slow = closedPanel();
        open(quick);
        open(slow);
        for (let i = 0; i < 12; ++i) {
            PanelMotion.step(quick, frame, 1, curve);
            PanelMotion.step(slow, frame, 2, curve);
            PanelMotion.step(slow, frame, 2, curve);
        }
        fuzzyCompare(slow.travel, quick.travel, 3);
    }
}
