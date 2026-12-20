const fs=require("node:fs"), assert=require("node:assert/strict");
const {chromium}=require(process.env.OMNI_PW);
const base="http://127.0.0.1:18861";
const user=JSON.parse(fs.readFileSync(".omni-ci-user.json","utf8"));
let stage="abrir Chromium";
(async()=>{
  const browser=await chromium.launch({channel:"chrome", headless:true,args:["--no-sandbox"]});
  try {
    const ctx=await browser.newContext({serviceWorkers:"block"});
    await ctx.route("**/*", route=>route.request().url().startsWith(base+"/") ? route.continue() : route.abort());
    const page=await ctx.newPage();
    stage="landing anônima";
    assert.equal((await page.goto(base+"/")).status(),200);
    await page.locator('img[alt="InfoHelp Omni"]').first().waitFor({state:"visible",timeout:12000});
    assert.ok(await page.locator('a[href^="mailto:"]').count()>=2);
    stage="login por senha";
    await page.locator('a[href="/login"]').first().click();
    await page.waitForURL("**/login**");
    await page.locator('input[type="email"]').first().fill(user.email);
    await page.locator('input[type="password"]').first().fill(user.password);
    await page.locator('button[type="submit"]').first().click();
    stage="página protegida e sessão confirmada";
    await page.waitForURL(url=>url.origin===base && url.pathname.startsWith("/app"),{timeout:20000});
    assert.ok((await page.goto(base+"/app")).ok());
    assert.ok(new URL(page.url()).pathname.startsWith("/app"));
    assert.ok((await page.goto(base+"/")).ok());
    assert.ok(new URL(page.url()).pathname.startsWith("/app"));
  } finally { await browser.close(); }
})().catch(()=>{console.error("Falha no estágio de navegador: "+stage);process.exitCode=1;});
