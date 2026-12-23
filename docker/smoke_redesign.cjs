// Run with Playwright 1.55 and a local Compose stack seeded with demo data.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { chromium } = require("playwright");

const phase = process.argv[2];
assert(["before", "after"].includes(phase));
const output = path.join(process.env.UI_SCREENSHOTS, phase);
const vars = Object.fromEntries(fs.readFileSync(process.env.UI_ENV_FILE, "utf8")
  .split(/\r?\n/).filter(line => /^[A-Z_][A-Z_0-9]*=/.test(line))
  .map(line => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
const admin = process.env.UI_ADMIN_URL;
const api = process.env.UI_API_URL;

async function checkControls(page, name) {
  const filters = {
    "location-presets": ["#locationPresetSearch", "q"],
    "biometric-telemetry": ["#searchTerm", "searchTerm"],
    "support-inbox": ['input[name="search"]', "search"],
  };
  if (filters[name]) {
    const [input, param] = filters[name];
    await page.locator(input).fill("demo-ui");
    const form = page.locator(input).locator("xpath=ancestor::form");
    await form.locator('button[type="submit"]').first().click();
    await page.waitForURL(url => url.searchParams.get(param) === "demo-ui");
  }
  if (name === "notifications") {
    const filter = page.locator("#isReadFilter");
    await filter.selectOption({ index: 1 });
    assert(await filter.inputValue());
  }
  if (name === "dashboard") {
    const month = page.locator('[data-period="month"]');
    await month.click();
    assert.equal(await month.getAttribute("aria-pressed"), "true");
    assert((await page.locator("#eventsChartData tr").count()) > 0);
    const activityMenu = page.locator(".operations-nav button").filter({ hasText: "Hoạt động" });
    if (await activityMenu.isVisible()) {
      await activityMenu.click();
      const eventLink = page.locator(".operations-nav .dropdown-menu.show").getByRole("link", { name: "Sự kiện", exact: true });
      assert(await eventLink.isVisible());
      await page.keyboard.press("Escape");
      assert.equal(await activityMenu.getAttribute("aria-expanded"), "false");
    } else {
      assert(await page.locator(".operations-nav").getByRole("link", { name: "Sự kiện", exact: true }).isVisible());
    }
  }
  if (name === "attendance") {
    const monitor = page.locator("[data-attendance-monitor]");
    const refresh = monitor.locator("[data-monitor-refresh]");
    const snapshotUrl = new URL(await monitor.getAttribute("data-attendance-monitor"), page.url());
    const snapshot = page.waitForResponse(response => response.url() === snapshotUrl.href);
    await refresh.click();
    assert((await snapshot).ok(), "Attendance snapshot should load using the current session");
    await page.waitForFunction(() =>
      document.querySelector("[data-monitor-status]")?.textContent.includes("Đã cập nhật lúc"));

    const denySnapshot = route => route.fulfill({ status: 403, body: "" });
    await page.route(snapshotUrl.href, denySnapshot);
    try {
      await refresh.click();
      await page.waitForFunction(() =>
        document.querySelector("[data-monitor-status]")?.textContent.includes("quyền truy cập đã thay đổi"));
    } finally {
      await page.unroute(snapshotUrl.href, denySnapshot);
    }
  }
  if (name === "profile" || name === "event-images") {
    const input = page.locator(name === "profile" ? "#profileAvatarFile" : "#Files");
    await input.setInputFiles({
      name: "demo.png",
      mimeType: "image/png",
      buffer: Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aD1sAAAAASUVORK5CYII=", "base64"),
    });
    assert.equal(await input.evaluate(element => element.files.length), 1);
  }
  const writeForm = {
    "access-denied": 'form[action="/Account/Logout"]',
    "forbidden": 'form[action="/Account/Logout"]',
    "event-points": "#point-create form",
    "event-types": "#event-type-create form",
    "qr-codes": "#generateForm",
    "users": "#users-create form",
    "support-detail": 'form[action*="UpdateStatus"]',
  }[name];
  if (writeForm) {
    const form = page.locator(writeForm).first();
    assert.equal(await form.getAttribute("method"), "post");
    assert((await form.locator('input[name="__RequestVerificationToken"]').count()) > 0);
  }
  if (name === "registrations") {
    const filter = page.locator('#registration-list select[name="status"]');
    const status = await filter.locator("option").nth(1).getAttribute("value");
    await filter.selectOption(status);
    if (new URL(page.url()).searchParams.get("status") !== status) {
      await filter.locator("xpath=ancestor::form").locator('button[type="submit"]').click();
    }
    await page.waitForURL(url => url.searchParams.get("status") === status);
  }
  const safeLinks = {
    "event-detail": 'main a[href*="/Registration"]',
    "report-detail": 'main a[href*="/Reports"]',
    "user-detail": 'main a[href*="/Users/EditProfile"]',
  };
  if (safeLinks[name]) {
    const link = page.locator(safeLinks[name]).first();
    const href = await link.getAttribute("href");
    await link.click();
    await page.waitForURL(url => url.pathname === new URL(href, admin).pathname);
  }
}

async function apiLogin(code, password) {
  const res = await fetch(api + "/api/Auth/login", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ code, password }),
  });
  assert(res.ok, "Demo API login failed");
  return (await res.json()).data;
}

async function run(browser) {
  const account = await apiLogin("LOCALADMIN", vars.UNIYOUTH_DEMO_ADMIN_PASSWORD);
  const query = async (route) => {
    const res = await fetch(api + route, { headers: { Authorization: "Bearer " + account.token } });
    assert(res.ok, route);
    const { data } = await res.json();
    return data.items ?? data;
  };
  const fixturesPath = path.join(process.env.UI_SCREENSHOTS, "web-fixtures.json");
  const fixtures = phase === "before" ? {
    event: (await query("/api/events/admin?pageSize=1"))[0].eventId,
    chat: (await query("/api/support-chat/conversations?pageSize=1"))[0].conversationId,
    user: account.user.userId,
  } : JSON.parse(fs.readFileSync(fixturesPath, "utf8"));
  fs.mkdirSync(output, { recursive: true });
  if (phase === "before") fs.writeFileSync(fixturesPath, JSON.stringify(fixtures));
  const { event, chat, user } = fixtures;
  const context = await browser.newContext({ viewport: { width: 1440, height: 1000 }, reducedMotion: "reduce" });
  const page = await context.newPage();
  await page.goto(admin + "/Account/Login");
  await page.locator("#Code").fill("LOCALADMIN");
  await page.locator('input[name="Password"]').fill(vars.UNIYOUTH_DEMO_ADMIN_PASSWORD);
  await page.locator('#loginForm button[type="submit"]').click();
  await page.waitForURL(url => !url.pathname.toLowerCase().includes("/account/login"));
  const memberContext = await browser.newContext({ viewport: { width: 1440, height: 1000 }, reducedMotion: "reduce" });
  const member = await apiLogin("LOCALMEMBER", vars.UNIYOUTH_DEMO_MEMBER_PASSWORD);
  await memberContext.addCookies([{ name: "UniYouthAuth", value: member.token, url: admin }]);

  const cases = [
    ["access-denied", "/Account/AccessDenied", 'form[action="/Account/Logout"]'],
    ["event-images", "/EventImages?eventId=" + event, "#uploadForm"],
    ["event-points", "/EventPoints?eventId=" + event, "#createRoleType"],
    ["event-detail", "/Events/Details/" + event, 'a[href*="/EventImages"]'],
    ["event-types", "/EventTypes", 'form[action="/EventTypes/Create"]'],
    ["location-presets", "/LocationPresets", "#locationPresetSearch"],
    ["notifications", "/Notifications", "#isReadFilter"],
    ["profile", "/Profile", "#profileAvatarFile"],
    ["qr-codes", "/QrCodes?eventId=" + event, "#generateForm"],
    ["registrations", "/Registration?eventId=" + event, 'select[name="status"]'],
    ["biometric-telemetry", "/Reports/BiometricTelemetry", "#onlyInvalid"],
    ["report-detail", "/Reports/Detail?eventId=" + event, "#attendanceRateProgressDescription"],
    ["forbidden", "/", 'form[action="/Account/Logout"]', 403],
    ["support-inbox", "/support-chat", 'form[method="get"]'],
    ["support-detail", "/support-chat/" + chat, "[data-conversation-id]"],
    ["users", "/Users", 'form[action="/Users/Create"]'],
    ["user-detail", "/Users/Detail/" + user, 'a[href*="/Users/EditProfile"]'],
  ];
  if (process.env.UI_UNAUTHORIZED_URL) {
    cases.push(["unauthorized", process.env.UI_UNAUTHORIZED_URL, 'a[href="/Account/Login"]', 401]);
  }
  if (process.env.UI_ROUTES === "all") {
    const presets = await query("/api/admin/location-presets?pageSize=1");
    cases.push(
      ["dashboard", "/", "#eventsChartData"],
      ["login", "/Account/Login", "#loginForm"],
      ["forgot-password", "/Account/ForgotPassword", "form"],
      ["events", "/Events", "#filterForm"],
      ["event-create", "/Events/Create", 'main form[method="post"]'],
      ["event-edit", "/Events/Edit/" + event, 'main form[method="post"]'],
      ["reports", "/Reports", 'main form[method="get"]'],
      ["attendance", "/Attendance?eventId=" + event, "main h1"],
      ["user-edit", "/Users/EditProfile/" + user, 'main form[method="post"]'],
      ["error", "/Home/Error", "#pageErrorTitle", 500],
    );
    if (presets.length) {
      cases.push(["location-edit", "/LocationPresets/Edit/" + presets[0].locationPresetId, 'main form[method="post"]']);
    }
  }

  const failures = [];
  const widths = (process.env.UI_VIEWPORTS || "390").split(",").map(Number);
  for (const [name, route, selector, status = 200] of cases) {
    if (process.env.UI_ONLY && !process.env.UI_ONLY.split(",").includes(name)) continue;
    const active = name === "forbidden" ? await memberContext.newPage()
      : ["login", "forgot-password"].includes(name) ? await browser.newPage({ viewport: { width: 1440, height: 1000 } })
      : page;
    try {
      const url = route.startsWith("http") ? route : admin + route;
      const response = await active.goto(url, { waitUntil: "load" });
      assert.equal(response.status(), status);
      assert.equal(new URL(active.url()).pathname.toLowerCase(), new URL(url).pathname.toLowerCase());
      await active.locator(selector).first().waitFor({ state: "attached", timeout: 5000 });
      const h1 = name === "login" ? active.locator("h1, h2").first() : active.locator("main h1").first();
      assert((await h1.innerText()).trim());
      await active.setViewportSize({ width: 1440, height: 1000 });
      await active.evaluate(() => document.fonts.ready);
      const mask = name === "qr-codes" ? [active.locator("main code"), active.locator("#qrDetailModal")] : [];
      await active.screenshot({ path: path.join(output, "web-" + name + ".png"), fullPage: true, animations: "disabled", mask });
      if (phase === "after" || process.env.UI_MOBILE_SHOTS === "1") {
        for (const width of widths) {
          await active.setViewportSize({ width, height: width === 390 ? 844 : 1000 });
          await active.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
          if (phase === "after") {
            const actual = await active.evaluate(() => document.documentElement.scrollWidth);
            assert(actual <= width + 1, width + " px viewport, document width " + actual);
          }
          if (width === 390 && process.env.UI_MOBILE_SHOTS === "1") {
            await active.screenshot({ path: path.join(output, "web-" + name + "-390.png"), fullPage: true, animations: "disabled", mask });
          }
        }
      }
      if (phase === "after") {
        if (process.env.UI_LAYOUT === "operations" && !["access-denied", "forbidden", "unauthorized", "login", "forgot-password"].includes(name)) {
          assert.equal(await active.locator(".operations-nav").count(), name === "error" ? 0 : 1);
        }
        await active.setViewportSize({ width: 390, height: 844 });
        if (process.env.UI_RECORD === "1" && name === "dashboard") {
          assert(await active.locator(".light-nav-toggle").first().isVisible(), "Mobile menu should be available");
        }
        for (const link of await active.locator(".uy-task-nav a").all()) {
          const target = await link.getAttribute("href");
          assert.equal(await active.locator(target).count(), 1, "Missing task link target");
          await link.click();
          assert.equal(new URL(active.url()).hash, target);
        }
        await active.setViewportSize({ width: 1440, height: 1000 });
        if (process.env.UI_RECORD === "1" && name === "dashboard") {
          assert(await active.locator(".light-nav-toggle").first().isHidden(), "Desktop menu groups should appear once");
        }
        await checkControls(active, name);
      }
      console.info("PASS", phase, name);
    } catch (error) {
      failures.push(name);
      console.error("FAIL", phase, name, error.message);
      await active.setViewportSize({ width: 1440, height: 1000 });
    }
  }
  assert.deepEqual(failures, []);
  if (phase === "after" && process.env.UI_RECORD === "1") {
    const clip = await browser.newContext({
      storageState: await context.storageState(),
      viewport: { width: 1280, height: 800 },
      recordVideo: { dir: "/tmp/uniyouth-video", size: { width: 1280, height: 800 } },
    });
    const recorded = await clip.newPage();
    const video = recorded.video();
    try {
      await recorded.goto(admin + "/");
      await recorded.locator('[data-period="month"]').click();
      await recorded.waitForTimeout(600);
      await recorded.locator('[data-period="quarter"]').click();
      await recorded.waitForTimeout(650);
      await recorded.locator(".operations-nav").getByRole("link", { name: "Sự kiện", exact: true }).click();
      await recorded.waitForTimeout(600);
      await recorded.locator("#filterForm").locator("input[type=text]").first().focus();
      await recorded.waitForTimeout(650);
    } finally {
      await clip.close();
      await video.saveAs(path.join(output, "web-motion.webm"));
    }
  }
}

(async () => {
  const browser = await chromium.launch({
    args: ["--no-sandbox"],
    executablePath: process.env.UI_CHROMIUM_EXECUTABLE || undefined,
  });
  try {
    await run(browser);
  } finally {
    await browser.close();
  }
})().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
