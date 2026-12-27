import { readFileSync } from 'node:fs';
import { test, expect } from '@playwright/test';

// Runs the iOS app's bridge script (ios/RoomHop/Bridge.js) in front of the page, the way the app does,
// with a stand-in for WebKit's message handler.
const bridge = readFileSync('ios/RoomHop/Bridge.js', 'utf8');

test('iOS bridge: storage, public links, scan button and printing go through the app', async ({ page }) => {
  await page.route('**/roomhop.config.json', (r) => r.fulfill({ status: 404, body: 'Not found' }));
  const saved = { 'roomhop:seenTour': 'true', 'roomhop:signText': '"From the app file"' };
  await page.addInitScript(`window.sent=[]; window.webkit={messageHandlers:{app:{postMessage:m=>sent.push(m)}}};
    (function(){'use strict'; const SAVED=${JSON.stringify(saved)};\n${bridge}\n})();`);
  await page.goto('./');
  const sent = (type) => page.evaluate((t) => window.sent.filter((m) => m.type === t), type);

  await expect(page.locator('#tourBanner')).toBeHidden();   // seenTour came from SAVED
  await expect(page.locator('#welcome')).toBeHidden();
  await expect.poll(async () => (await sent('ready')).length).toBe(1);
  await page.locator('#scanBtn').click();
  expect(await sent('scan')).toHaveLength(1);

  await page.locator('#moreBtn').click();
  await page.locator('#signsBtn').click();
  await expect(page.locator('#sgText')).toHaveValue('From the app file');
  await expect(page.locator('#sgBase')).toHaveValue('https://bnelford.github.io/roomhop/');
  await page.locator('#sgPrint').click();
  await expect.poll(async () => (await sent('print')).length).toBe(1);
  const rooms = await page.locator('#sgOut img').count();
  expect((await sent('print'))[0].images).toHaveLength(rooms);
  await expect(page.locator('body')).not.toHaveClass(/printing/);

  expect((await sent('set')).map((m) => m.key)).toContain('roomhop:signText');
  expect(await page.evaluate(() => Object.keys(localStorage).filter((k) => k.startsWith('roomhop:')))).toEqual([]);
});

test('iOS first launch: a full-screen welcome leads to the tour, the schedule loader or the sample', async ({ page }) => {
  await page.addInitScript(`window.sent=[]; window.webkit={messageHandlers:{app:{postMessage:m=>sent.push(m)}}};
    (function(){'use strict'; const SAVED={};\n${bridge}\n})();`);   // every load is a first launch
  const welcome = page.locator('#welcome');

  await page.goto('./');
  await expect(welcome).toBeVisible();
  await expect(page.locator('#tourBanner')).toBeHidden();
  await expect.poll(() => page.evaluate(() => window.sent.filter((m) => m.key === 'roomhop:seenTour' || m.type === 'ready').map((m) => m.type))).toEqual(['set', 'ready']);
  expect(await welcome.boundingBox()).toEqual({ x: 0, y: 0, ...page.viewportSize() });
  await page.locator('#wLook').click();
  await expect(welcome).toBeHidden();
  await expect(page.locator('#scrim')).toBeHidden();

  await page.reload();
  await page.locator('#wLoad').click();
  await expect(welcome).toBeHidden();
  await expect(page.locator('#impUrl')).toBeVisible();

  await page.reload();
  await page.locator('#wTour').click();
  await expect(welcome).toBeHidden();
  for (let i = 0; i < 12; i++) {
    await expect(page.locator('#tCap .dots i.on')).toHaveCount(i + 1);
    await page.locator('#tNext').click();
  }
  await page.locator('#tourLoad').click();   // the end card's way on to a real event
  await expect(page.locator('#tCap')).toHaveCount(0);
  await expect(page.locator('#impUrl')).toBeVisible();
});

test('the scan button stays hidden in a browser', async ({ page }) => {
  await page.goto('./');
  await expect(page.locator('#shareBtn')).toBeVisible();
  await expect(page.locator('#scanBtn')).toBeHidden();
  await expect(page.locator('#welcome')).toBeHidden();
});

// A real event called "Demo…" used to be replaced by the sample on reload.
const demoCon = { name: 'DemoCon', venues: [{ id: 'Stage', name: 'Stage' }],
  sessions: [{ id: 's1', title: 'Opening', start: '2026-11-12T09:00:00-08:00', end: '2026-11-12T09:30:00-08:00', venue: 'Stage' }] };
async function loadDemoCon(page) {
  await page.locator('#moreBtn').click();
  await page.locator('#importBtn').click();
  await page.locator('#imp').fill(JSON.stringify(demoCon));
  await page.locator('#doImp').click();
  await expect(page.locator('#confName')).toHaveText('DemoCon');
}

test('an event whose name starts with "Demo" survives a reload, with its stars and no sample blocks', async ({ page }) => {
  await page.clock.install({ time: new Date('2026-11-12T07:00:00-08:00') });
  await page.goto('./');
  await loadDemoCon(page);
  await expect(page.locator('.lane.me .b')).toHaveCount(0);
  await page.locator('.lane:not(.me) .s', { hasText: 'Opening' }).click();
  await page.locator('#starOne').click();
  await page.reload();
  await expect(page.locator('#confName')).toHaveText('DemoCon');
  await expect(page.locator('.lane.me .s')).toHaveCount(1);
});

for (const allowed of [true, false]) {
  test(`iOS reminders: permission ${allowed ? 'granted schedules the starred session' : 'denied turns the button back off'}`, async ({ page }) => {
    await page.clock.install({ time: new Date('2026-11-12T07:00:00-08:00') });
    await page.addInitScript(`window.sent=[]; window.webkit={messageHandlers:{app:{postMessage:m=>sent.push(m)},allowReminders:{postMessage:async()=>${allowed}}}};
      (function(){'use strict'; const SAVED={'roomhop:seenTour':'true'};\n${bridge}\n})();`);
    await page.goto('./');
    const last = () => page.evaluate(() => window.sent.filter((m) => m.type === 'reminders').pop().list);
    await loadDemoCon(page);
    await page.locator('.lane:not(.me) .s', { hasText: 'Opening' }).click();
    await page.locator('#starOne').click();
    await page.locator('#closeS').click();
    expect(await last()).toEqual([]);   // off until asked for
    await page.locator('#moreBtn').click();
    await page.locator('#remindBtn').click();
    await expect(page.locator('#remindBtn')).toHaveAttribute('aria-pressed', String(allowed));
    if (allowed) {
      expect(await last()).toEqual([{ at: Date.parse('2026-11-12T08:55:00-08:00'), title: expect.stringContaining('Opening'), body: 'Stage' }]);
      await page.locator('#remindBtn').click();
    } else await expect(page.locator('#toast')).toContainText('Notifications are off');
    await expect.poll(last).toEqual([]);
  });
}
