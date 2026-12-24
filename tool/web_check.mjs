// Opens the web build at several sizes, adds an item, turns a page and changes
// a setting. Fails on any error in the page.
import { chromium } from "playwright-core";
import { createServer } from "node:http";
import { readFile, mkdir } from "node:fs/promises";
import { extname, join } from "node:path";

const types = { ".html": "text/html", ".js": "text/javascript", ".json": "application/json", ".wasm": "application/wasm", ".png": "image/png", ".svg": "image/svg+xml", ".ttf": "font/ttf", ".otf": "font/otf" };
createServer(async (q, r) => {
  const path = decodeURIComponent(new URL(q.url, "http://x").pathname);
  try { const f = await readFile(join("webapp/dist", path === "/" ? "index.html" : path)); r.setHeader("content-type", types[extname(path) || ".html"] ?? "application/octet-stream"); r.end(f); }
  catch { r.statusCode = 404; r.end(); }
}).listen(8124);

await mkdir("web-check", { recursive: true });
const browser = await chromium.launch({ channel: "chrome" }), problems = [];
async function open(name, options) {
  const context = await browser.newContext({ locale: "en-IN", ...options }), page = await context.newPage();
  page.on("pageerror", (e) => problems.push(`${name}: ${e.message}`));
  page.on("console", (m) => { if (m.type() === "error") problems.push(`${name}: ${m.text()}`); });
  const outside = new Set(); page.on("request", (q) => { const h = new URL(q.url()).host; if (h && h !== "localhost:8124") outside.add(h); });
  const start = Date.now(); await page.goto("http://localhost:8124/"); await page.waitForSelector("#wait", { state: "detached", timeout: 60000 }); await page.waitForTimeout(2500);
  console.log(name, "opened in", Date.now() - start, "ms; other addresses used:", [...outside].join(" ") || "none");
  return { page, shot: (n) => page.screenshot({ path: `web-check/${name}-${n}.png` }) };
}
const tap = async (page, role, text) => { await page.getByRole(role, { name: text }).first().click({ timeout: 15000 }); await page.waitForTimeout(1200); };

for (const [name, options] of Object.entries({
  desktop: { viewport: { width: 1440, height: 900 } },
  laptop: { viewport: { width: 1024, height: 700 }, colorScheme: "dark" },
  small: { viewport: { width: 1280, height: 680 } },
  phone: { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true },
})) {
  const { page, shot } = await open(name, options);
  // A finger or a mouse on the tab itself, whatever the page's structure is.
  const go = async (label) => {
    const tab = options.hasTouch ? page.getByRole("tab", { name: label }) : page.locator("flt-semantics").filter({ hasText: new RegExp(`^${label}`) }).last(), box = await tab.boundingBox();
    const at = [box.x + box.width / 2, box.y + box.height / 2];
    if (options.hasTouch) await page.touchscreen.tap(...at); else await page.mouse.click(...at);
    await page.waitForTimeout(600); 
  };
  try {
    await shot("1-calendar");
    await page.getByRole("button", { name: "Next month" }).first().click(); await page.waitForTimeout(350); await shot("2-turning"); await page.waitForTimeout(1500); await shot("3-next-month");
    await tap(page, "button", "Previous month"); await page.waitForTimeout(800);
    if (options.viewport.width >= 1100) {
      await tap(page, "button", "Add a renewal"); await shot("4-add");
      await page.getByLabel("Search or type a name").first().click(); await page.keyboard.type("Netflix", { delay: 30 }); await page.waitForTimeout(500);
      await tap(page, "button", "Netflix"); await tap(page, "button", "Clear search"); await tap(page, "button", "Rent"); await shot("5-filled");
      for (const i of [0, 0]) { await page.getByRole("button", { name: /^Next payment$/ }).nth(i).click({ timeout: 15000 }); await page.waitForTimeout(700); await tap(page, "button", "OK"); }
      await tap(page, "button", "Add 2 to my calendar"); await page.waitForTimeout(800); await shot("6-saved");
      await go("Everything"); await page.waitForTimeout(1000); await shot("7-everything");
      await go("Settings"); await page.waitForTimeout(1000); await shot("8-settings");
    } else {
    await tap(page, "button", "Add a renewal"); await shot("4-add");
    await page.getByLabel("Name").first().click(); await page.keyboard.type("Netflix", { delay: 30 });
    await page.getByLabel(/Price/).first().click(); if (name === "desktop") await page.waitForTimeout(40); else await page.waitForTimeout(400); await page.keyboard.type("649", { delay: 30 }); await page.waitForTimeout(900); await shot("5-filled");
    const typed = await page.getByLabel(/Price/).first().inputValue(); if (typed !== "649") problems.push(`${name}: the price became ${typed}`);
    await tap(page, "button", "Save"); await page.waitForTimeout(800); await shot("6-saved");
    await go("Everything"); await page.waitForTimeout(1000); await page.getByText("Search 4 items").first().waitFor({ state: "attached", timeout: 5000 }).catch(() => page.getByLabel(/Search 4 items/).first().waitFor({ state: "attached", timeout: 5000 })); await shot("7-everything");
    await tap(page, "button", "Add several at once"); await shot("10-several");
    await page.getByRole("checkbox", { name: "YouTube Premium" }).or(page.getByRole("button", { name: "YouTube Premium" })).first().click({ timeout: 15000 }); await page.waitForTimeout(400);
    await page.getByRole("checkbox", { name: "Rent" }).or(page.getByRole("button", { name: "Rent" })).first().click({ timeout: 15000 }); await page.waitForTimeout(600); await shot("11-chosen");
    await tap(page, "button", "Continue with 2"); await shot("12-dates");
    await tap(page, "button", "Back"); await tap(page, "button", "Cancel"); await tap(page, "button", "Leave");
    await go("Settings"); await page.waitForTimeout(1000); await shot("8-settings");
    }
    await page.reload(); await page.waitForSelector("#wait", { state: "detached", timeout: 60000 }); await page.waitForTimeout(2500); await shot("9-reloaded");
  } catch (e) { problems.push(`${name}: ${e.message.split("\n")[0]}`); await shot("failed"); }
  await page.close();
}
await browser.close();
console.log(problems.length ? `PROBLEMS\n${problems.join("\n")}` : "No problems");
process.exit(problems.length ? 1 : 0);
