import { describe, it, expect } from 'vitest';
import { leaveReminders, LEAD, MAX_REMINDERS } from '../../src/reminders.js';
import { demoData, isDemo } from '../../src/demo.js';

const MIN = 60000, T0 = Date.UTC(2026, 10, 12, 9), at = (m) => T0 + m * MIN;
const data = {
  buildings: { a: { walk: { a: 1, b: 6 } }, b: { walk: { a: 6, b: 1 } } },
  venues: [{ id: 'A', name: 'Hall A', building: 'a' }, { id: 'B', name: 'Hall B', building: 'b' }],
};
const item = (title, start, venue, len = 30) => ({ title, start: at(start), end: at(start + len), venue });
const run = (items, here = null, now = T0) => leaveReminders(data, items, here, now, (t) => new Date(t).toISOString().slice(11, 16));

describe('leaveReminders', () => {
  it('fires LEAD before the leave-by time, counting the walk from "I\'m at"', () => {
    expect(run([item('Talk', 60, 'B')], 'A')).toEqual([
      { at: at(54) - LEAD, title: 'Leave by 09:54: Talk', body: '6 min walk to Hall B. Starts 10:00.' }]);
  });
  it('walks to later items from the one before, not from where you are now', () => {
    const r = run([item('One', 60, 'B'), item('Two', 120, 'B'), item('Three', 180, 'A')], 'A');
    expect(r.map((x) => x.at)).toEqual([at(54) - LEAD, at(120) - LEAD, at(174) - LEAD]);
  });
  it('falls back to the start time when the walk or the room is unknown', () => {
    expect(run([item('Talk', 60, 'B')])[0]).toEqual({ at: at(60) - LEAD, title: 'Starts 10:00: Talk', body: 'Hall B' });
    expect(run([{ ...item('Call', 60, null), place: 'Lobby' }], 'A')[0].body).toBe('Lobby');
  });
  it('drops anything started or already due, and stays under the iOS limit', () => {
    expect(run([item('Started', -5, 'A'), item('Too soon', 10, 'B')], 'A')).toEqual([]);
    const many = Array.from({ length: 80 }, (_, i) => item('S' + i, 60 + i * 40, 'A'));
    expect(run(many)).toHaveLength(MAX_REMINDERS);
  });
});

describe('isDemo', () => {
  it('is only true for the built-in sample', () => {
    expect(isDemo(demoData())).toBe(true);
    for (const name of ['DemoCon', 'Democracy Summit', 'Demo: something else']) expect(isDemo({ name })).toBe(false);
  });
});
