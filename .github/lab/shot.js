// 用無頭瀏覽器開網址、截圖：node shot.js <網址> <輸出.png> [等幾毫秒] [寬] [高]
const { chromium } = require('playwright');
(async () => {
  const [url, out, wait = '2500', w = '1280', h = '800'] = process.argv.slice(2);
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 1, colorScheme: 'light' });
  await page.goto(url, { waitUntil: 'networkidle', timeout: 30000 }).catch(e => console.log('goto:', e.message));
  await page.waitForTimeout(+wait);
  // Alerts 頁：把規則展開，看得到 CxcxcWebDown
  if (url.includes('/alerts')) {
    for (const el of await page.locator('button.mantine-Accordion-control').all()) { await el.click().catch(() => {}); }
    await page.waitForTimeout(800);
  }
  await page.screenshot({ path: out, fullPage: false });
  await browser.close();
})();
