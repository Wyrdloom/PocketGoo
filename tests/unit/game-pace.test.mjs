import { describe, expect, it } from 'vitest';
import { Pace } from '../../webapp/src-js/game-pace.js';

// Plays for some seconds on a device where a frame takes `cost(step)`, and tells every step it went to.
function play(pace, seconds, cost, scene = 'still') {
    const steps = [];
    for (let at = 0; at < seconds;) {
        const took = cost(pace.step);
        at += took;
        if (pace.frame(took, scene)) steps.push(pace.step);
    }
    return steps;
}
const quick = () => 1 / 60;

describe('how much of a game is drawn', () => {
    it('is all of it while frames come quickly', () => {
        expect(play(new Pace(), 120, quick)).toEqual([]);
    });

    it('is a slower background first, with every blade of grass', () => {
        const pace = new Pace();
        play(pace, 5, step => step ? 0.017 : 0.04);
        expect(pace.step).toBe(1);
    });

    it('is a still background when a slower one is not enough', () => {
        const pace = new Pace();
        play(pace, 10, step => [0.04, 0.038, 0.02][step]);
        expect(pace.step).toBe(2);
    });

    it('has thinner grass at once while the camera moves, since no background can be kept', () => {
        expect(play(new Pace(), 10, step => step < 3 ? 0.04 : 0.02, 'moving')).toEqual([3]);
    });

    it('comes back once a busy computer is free again', () => {
        const pace = new Pace();
        play(pace, 60, step => [0.12, 0.1, 0.085, 0.07, 0.058, 0.045][step]);
        expect(pace.step).toBe(5);
        play(pace, 90, quick);
        expect(pace.step).toBe(0);
    });

    it('keeps some grass standing on a device that can still be played on with it', () => {
        const pace = new Pace();
        play(pace, 300, step => [0.08, 0.065, 0.055, 0.045, 0.037, 0.017][step]);
        expect(pace.step).toBe(4);
    });

    it('is tried again less and less often on a device that is too slow for it', () => {
        const pace = new Pace();
        const slow = step => step ? 0.017 : 0.03;
        const early = play(pace, 120, slow).length;
        play(pace, 600, slow);
        expect(play(pace, 120, slow).length).toBeLessThan(early);
        expect(pace.step).toBeLessThanOrEqual(1);
    });

    it('is all of it when drawing less does not help, and the grass never gets thinner', () => {
        const pace = new Pace();
        expect(Math.max(...play(pace, 600, () => 1 / 30))).toBe(2);
        expect(pace.step).toBe(0);
    });

    it('does not mind a hitch, a pause, or a game with nothing solid', () => {
        const pace = new Pace();
        for (const wait of [0.2, 0.2, 0.2, 0.2, 5, 0.2]) expect(pace.frame(wait, 'still')).toBe(false);
        expect(play(pace, 60, quick)).toEqual([]);
        expect(play(pace, 60, () => 0.05, '')).toEqual([]);
    });
});
