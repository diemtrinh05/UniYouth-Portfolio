// Run with Playwright on the isolated uniyouth-perf Docker network.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const { chromium } = require("playwright");

const admin = "http://web-admin:8080";
const api = "http://backend-api:8080";
const variables = Object.fromEntries(fs.readFileSync("/config", "utf8").trim().split(/\r?\n/)
  .map(line => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));

async function run(browser) {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, reducedMotion: "reduce" });
  const login = await page.request.post(api + "/api/Auth/login", {
    data: { code: "PERF-3", password: variables.PERF_MEMBER_PASSWORD },
  });
  assert(login.ok(), "Synthetic member login");
  const { data: { token } } = await login.json();
  const headers = { Authorization: "Bearer " + token };
  const history = await page.request.get(api + "/api/attendance/my-history?pageSize=20", { headers });
  assert(history.ok());
  const { data: { items } } = await history.json();
  const record = items.find(item => item.isValid === true);
  const submit = await page.request.post(api + "/api/attendance/corrections", {
    headers,
    data: { attendanceId: record.attendanceID, requestedValidity: false, reason: "Kiểm thử xét duyệt trên Web" },
  });
  assert.equal(submit.status(), 201);
  const { data: { id } } = await submit.json();

  await page.goto(admin + "/Account/Login");
  await page.locator("#Code").fill("LOCALADMIN");
  await page.locator('input[name="Password"]').fill(variables.PERF_ADMIN_PASSWORD);
  await page.locator('#loginForm button[type="submit"]').click();
  await page.waitForURL(url => !url.pathname.toLowerCase().endsWith("/account/login"));
  const listing = await page.goto(admin + "/AttendanceCorrections");
  assert.equal(listing.status(), 200);
  const card = page.locator('article[aria-labelledby="correction-' + id + '"]');
  const reply = card.getByRole("textbox", { name: "Phản hồi xét duyệt" });
  await reply.fill("Phản hồi từ kiểm thử trình duyệt");
  const reject = card.getByRole("button", { name: "Từ chối" });
  await reject.focus();
  await page.screenshot({ path: "/out/correction-pending-390.png", animations: "disabled" });
  await page.keyboard.press("Enter");
  await page.getByRole("status").getByText("Đã lưu quyết định xét duyệt.").waitFor();
  await page.getByRole("combobox", { name: "Trạng thái" }).selectOption("2");
  await page.getByRole("button", { name: "Lọc yêu cầu" }).click();
  assert.equal(await card.count(), 1);
  assert.equal(await card.getByText("Phản hồi từ kiểm thử trình duyệt").count(), 1);
  assert(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1));
  await page.screenshot({ path: "/out/correction-reviewed-390.png", animations: "disabled" });

  const memberHistory = await page.request.get(api + "/api/attendance/corrections/mine", { headers });
  assert(memberHistory.ok());
  const { data: memberRows } = await memberHistory.json();
  assert.equal(memberRows.find(row => row.id === id)?.status, 2);
  console.info("PASS 390px, labelled input, keyboard submit, authorized rejection and member history");
}

(async () => {
  const browser = await chromium.launch({ args: ["--no-sandbox", "--disable-dev-shm-usage"] });
  try {
    await run(browser);
  } finally {
    await browser.close();
  }
})().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
