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
    let currentPage=page, rootEvidence=null;
    let status=null, tokenStatus=null;
    page.on("response",res=>{
      const u=new URL(res.url());
      if(u.origin===base && u.pathname==="/auth/v1/token" && res.request().method()==="POST") tokenStatus=res.status();
      if(u.origin===base && res.request().isNavigationRequest() && res.frame()===page.mainFrame()) status=res.status();
    });
    async function verificarWorkspace(target=page){
      const shell=target.locator('[data-casca="raiz"]');
      await shell.waitFor({state:"visible",timeout:12000});
      await shell.locator('[title="Omni QA Fixture"]').first().waitFor({state:"visible",timeout:12000});
      assert.ok(await session(ctx));
    }
    try{
      stage="landing anônima";
      assert.equal((await page.goto(base+"/")).status(),200);
      await page.locator('img[alt="InfoHelp Omni"]').first().waitFor({state:"visible",timeout:12000});
      const demo=page.getByRole("link",{name:"Quero conhecer o Omni",exact:true});
      await demo.waitFor({state:"visible",timeout:12000});
      const demoHref=new URL(await demo.getAttribute("href"));
      assert.equal(demoHref.protocol,"mailto:");
      assert.equal(demoHref.pathname,"omni@infohelpsolucoes.com.br");
      assert.equal(demoHref.searchParams.get("subject"),"Quero conhecer o InfoHelp Omni");
      const staffLink=page.getByRole("link",{name:"Acessar sistema",exact:true});
      assert.equal(await staffLink.getAttribute("href"),"/login");
      console.log("Destino da demonstração e entrada separada conferidos, sem envio de e-mail.");
      assert.equal(await session(ctx),false);
      console.log("Landing anônima InfoHelp conferida.");
      stage="formulário de login";
      await staffLink.click();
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
      stage="revisita da raiz em aba nova";
      const fresh=await ctx.newPage();
      currentPage=fresh;
      status=null; tokenStatus=null;
      rootEvidence={root:null,app:null,httpChain:false,goto:"pendente"};
      fresh.on("response",res=>{
        const req=res.request();
        if(!req.isNavigationRequest()||req.frame()!==fresh.mainFrame()) return;
        const u=new URL(res.url());
        if(u.origin!==base) return;
        status=res.status();
        if(u.pathname==="/") rootEvidence.root=res.status();
        if(isApp(u)){
          rootEvidence.app=res.status();
          let previous=req.redirectedFrom();
          while(previous){
            const prior=new URL(previous.url());
            if(prior.origin===base && prior.pathname==="/") rootEvidence.httpChain=true;
            previous=previous.redirectedFrom();
          }
        }
      });
      try {
        await fresh.goto(base+"/",{waitUntil:"commit",timeout:15000});
        rootEvidence.goto="confirmado";
      }catch(e){
        const reason=String(e?.message??"");
        const superseded=/net::ERR_ABORTED|interrupted by another navigation/i.test(reason);
        rootEvidence.goto=superseded?"substituido":"outra-falha";
        if(!superseded) throw e;
      }
      stage="novo documento da área protegida";
      await fresh.waitForURL(isApp,{waitUntil:"domcontentloaded",timeout:12000});
      const rootStatus=rootEvidence.root, appStatus=rootEvidence.app;
      assert.ok(Number.isInteger(appStatus)&&appStatus>=200&&appStatus<300);
      const mode=rootStatus>=300&&rootStatus<400&&rootEvidence.httpChain?"http":
        rootStatus>=200&&rootStatus<300?"stream":"invalido";
      assert.notEqual(mode,"invalido");
      stage="workspace na nova aba";
      await verificarWorkspace(fresh);
      console.log("Revisita nova da raiz confirmou documento do workspace, modo="+mode+"; raiz="+rootStatus+"; app="+appStatus+".");
    }catch{
      let cookie=false;
      try{cookie=await session(ctx);}catch{}
      console.error("Falha no estágio de navegador: "+stage+"; rota="+routeCategory(currentPage.url())+
        "; status="+(status??"não-observado")+"; status-token="+(tokenStatus??"não-observado")+"; cookie-sessão="+cookie);
      if(rootEvidence) console.error("Revisita: raiz="+(rootEvidence.root??"não-observado")+
        "; app="+(rootEvidence.app??"não-observado")+"; cadeia-http="+rootEvidence.httpChain+"; goto="+rootEvidence.goto);
      process.exitCode=1;
    }
  } finally { await browser.close(); }
})().catch(()=>{console.error("Falha no estágio de navegador: "+stage);process.exitCode=1;});
