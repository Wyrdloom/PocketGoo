// Decides how much of a game is drawn, from how long its frames take. The steps, from Renderer::detail:
//   0 everything, every frame
//   1 what doesn't move only 10 times a second, so the wind is choppy and what's played is smooth
//   2 what doesn't move only once
//   3 and 4 thinner grass and leaves, and 5 flat ones
// The first two do nothing while the camera moves, and the last three next to nothing while it doesn't.
//
// A computer that's busy with something else is slow for a while and then isn't, so everything always comes back: it's tried
// again after frames have come quickly for some time, and less and less often on a device that turns out to be too slow for it.
const FRAMES = 40;
// The seconds a frame may take before another step is taken. Flat grass is only for when a game could hardly be played otherwise.
const SLOW = [1 / 42, 1 / 42, 1 / 42, 1 / 42, 1 / 20];
const QUICK = 1 / 50;
// A step has to make frames this much shorter to have been worth taking.
const BETTER = 0.88;
const FIRST_WAIT = 6;
const LONGEST_WAIT = 180;

export class Pace {
    step = 0;
    #from = 0;
    #frames = 0;
    #spent = 0;
    #slow = 0;
    #quick = 0;
    #before = 0;
    #tried = false;
    #wait = FIRST_WAIT;
    #hold = 0;
    #rest = 30;

    /// Call with the seconds each frame took, and Stage.scene_kind. True when `step` changed.
    frame(seconds, scene) {
        // (A long wait is a pause, not a slow frame)
        if (!scene || seconds > 0.25) return false;
        this.#spent += seconds;
        if (++this.#frames < FRAMES) return false;
        const spent = this.#spent, each = spent / this.#frames;
        this.#frames = this.#spent = 0;
        this.#hold = Math.max(this.#hold - spent, 0);
        const before = this.#before;
        this.#before = 0;
        if (before && each > before * BETTER) {
            if (this.step === 1) {
                this.#before = before;
                return this.#go(2);
            }
            // It wasn't what's drawn. (A phone saving its battery shows 30 frames a second whatever that is)
            this.#hold = this.#rest;
            this.#rest *= 4;
            return this.#go(this.#from);
        }
        this.#slow = each > SLOW[this.step] ? this.#slow + 1 : 0;
        this.#quick = each < QUICK ? this.#quick + spent : 0;
        // (Twice in a row, so a hitch while a game opens doesn't count)
        if (this.#slow > 1 && !this.#hold) {
            if (this.#tried) this.#wait = Math.min(this.#wait * 3, LONGEST_WAIT);
            this.#tried = false;
            this.#before = each;
            this.#from = this.step;
            return this.#go(scene === 'moving' ? Math.max(this.step + 1, 3) : this.step + 1);
        }
        if (this.step && this.#quick >= this.#wait) {
            this.#tried = true;
            return this.#go(scene === 'moving' && this.step <= 3 ? 0 : this.step - 1);
        }
        return false;
    }

    #go(step) {
        this.#slow = this.#quick = 0;
        this.step = step;
        return true;
    }
}
