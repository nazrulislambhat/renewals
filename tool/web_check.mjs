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
  phone: { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true },
})) {
  const { page, shot } = await open(name, options);
  // A finger or a mouse on the tab itself, whatever the page's structure is.
  const go = async (label) => {
    const box = await page.locator("flt-semantics").filter({ hasText: new RegExp(`^${label}`) }).last().boundingBox() ?? await page.getByText(label).last().boundingBox();
    const at = [box.x + box.width / 2, box.y + box.height / 2]; console.log(name, label, at.map(Math.round).join());
    if (options.hasTouch) await page.touchscreen.tap(...at); else await page.mouse.click(...at);
    await page.waitForTimeout(600); console.log(name, "now selected:", await page.locator('[aria-selected="true"],[aria-current="true"]').allInnerTexts());
  };
  if (name === "phone") {
    console.log("DOM", await page.evaluate(() => [...document.querySelectorAll("flt-semantics")].filter((e) => { const b = e.getBoundingClientRect(); return b.top > 740; }).map((e) => { const b = e.getBoundingClientRect(); return `${e.getAttribute("role")}|${e.getAttribute("aria-label")}|${e.style.pointerEvents}|${e.hasAttribute("flt-tappable")}|${[b.x, b.y, b.width, b.height].map(Math.round)}|${e.innerText.slice(0, 20)}`; }).join(" ;; ")));
    for (const [k, y] of [["touch", 800], ["touch-label", 826], ["mouse", 800]]) {
      if (k === "mouse") await page.mouse.click(195, y); else await page.touchscreen.tap(195, y);
      await page.waitForTimeout(1500); await shot(`0-${k}`);
      await page.touchscreen.tap(65, y); await page.waitForTimeout(1200);
    }
  }
  try {
    await shot("1-calendar");
    await page.getByRole("button", { name: "Next month" }).first().click(); await page.waitForTimeout(350); await shot("2-turning"); await page.waitForTimeout(1500); await shot("3-next-month");
    await tap(page, "button", "Previous month"); await page.waitForTimeout(800);
    await tap(page, "button", "Add a renewal"); await shot("4-add");
    await page.getByLabel("Name").first().click(); await page.keyboard.type("Netflix", { delay: 30 });
    await page.getByLabel(/Price/).first().click(); if (name === "desktop") await page.waitForTimeout(40); else await page.waitForTimeout(400); await page.keyboard.type("649", { delay: 30 }); await page.waitForTimeout(900); await shot("5-filled");
    console.log(name, "price typed as", await page.getByLabel(/Price/).first().inputValue());
    await tap(page, "button", "Save"); await page.waitForTimeout(800); await shot("6-saved");
    await go("Everything"); await page.waitForTimeout(1000); await shot("7-everything");
    await go("Settings"); await page.waitForTimeout(1000); await shot("8-settings");
    await page.reload(); await page.waitForSelector("#wait", { state: "detached", timeout: 60000 }); await page.waitForTimeout(2500); await shot("9-reloaded");
  } catch (e) { problems.push(`${name}: ${e.message.split("\n")[0]}`); await shot("failed"); }
  await page.close();
}
await browser.close();
console.log(problems.length ? `PROBLEMS\n${problems.join("\n")}` : "No problems");
process.exit(problems.length ? 1 : 0);
