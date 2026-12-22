const fs=require("node:fs"), assert=require("node:assert/strict");
const {chromium}=require(process.env.OMNI_PW);
const base="http://127.0.0.1:8080";
const user=JSON.parse(fs.readFileSync(".omni-ci-user.json","utf8"));
const isApp=url=>url.origin===base && (url.pathname==="/app"||url.pathname.startsWith("/app/"));
const session=async ctx=>(await ctx.cookies(base)).some(c=>/^sb-deskcomm-auth(?:\.\d+)?$/.test(c.name) && Boolean(c.value));
function routeCategory(raw) {
  try {
    const url=new URL(raw);
    if(isApp(url)) return "app";
    if(url.origin!==base) return "fora-da-origem";
    const leaf=url.pathname.split("/")[1];
    return ["login","onboarding","get-started","account-suspended","auth","mfa"].includes(leaf)
      ? leaf : (url.pathname==="/"?"landing":"outra-rota-interna");
  } catch { return "rota-indisponivel"; }
}
let stage="abrir Chromium";
(async()=>{
  const browser=await chromium.launch({channel:"chrome", headless:true,args:["--no-sandbox"]});
  try {
    const ctx=await browser.newContext({serviceWorkers:"block"});
    await ctx.route("**/*", route=>route.request().url().startsWith(base+"/") ? route.continue() : route.abort());
    const page=await ctx.newPage();
    let status=null, tokenStatus=null;
    page.on("response",res=>{
      const u=new URL(res.url());
      if(u.origin===base && u.pathname==="/auth/v1/token" && res.request().method()==="POST") tokenStatus=res.status();
      if(u.origin===base && res.request().isNavigationRequest() && res.frame()===page.mainFrame()) status=res.status();
    });
    const shell=page.locator('[data-casca="raiz"]');
    async function verificarWorkspace(){
      await shell.waitFor({state:"visible",timeout:12000});
      await shell.locator('[title="Omni QA Fixture"]').first().waitFor({state:"visible",timeout:12000});
      assert.ok(await session(ctx));
    }
    try{
      stage="landing anônima";
      assert.equal((await page.goto(base+"/")).status(),200);
      await page.locator('img[alt="InfoHelp Omni"]').first().waitFor({state:"visible",timeout:12000});
      assert.ok(await page.locator('a[href^="mailto:"]').count()>=2);
      assert.equal(await session(ctx),false);
      console.log("Landing anônima InfoHelp conferida.");
      stage="formulário de login";
      await page.locator('a[href="/login"]').first().click();
      await page.waitForURL(u=>u.origin===base&&u.pathname==="/login");
      await page.locator('input[type="email"]').first().fill(user.email);
      await page.locator('input[type="password"]').first().fill(user.password);
      stage="envio do formulário";
      await page.locator('button[type="submit"]').first().click();
      console.log("Formulário de login enviado.");
      stage="redirecionamento após login";
      await page.waitForURL(isApp,{timeout:20000});
      stage="casca e workspace autenticados";
      await verificarWorkspace();
      console.log("Workspace sintético do atendente e cookie de sessão conferidos.");
      stage="abertura direta da área protegida";
      assert.ok((await page.goto(base+"/app")).ok());
      await page.waitForURL(isApp,{timeout:12000});
      await verificarWorkspace();
      console.log("Abertura direta de /app confirmou a sessão.");
      stage="revisita da raiz com sessão";
      assert.ok((await page.goto(base+"/")).ok());
      await page.waitForURL(isApp,{timeout:12000});
      await verificarWorkspace();
      console.log("Revisita da raiz retornou ao workspace autenticado.");
    }catch{
      let cookie=false;
      try{cookie=await session(ctx);}catch{}
      console.error("Falha no estágio de navegador: "+stage+"; rota="+routeCategory(page.url())+
        "; status="+(status??"não-observado")+"; status-token="+(tokenStatus??"não-observado")+"; cookie-sessão="+cookie);
      process.exitCode=1;
    }
  } finally { await browser.close(); }
})().catch(()=>{console.error("Falha no estágio de navegador: "+stage);process.exitCode=1;});
