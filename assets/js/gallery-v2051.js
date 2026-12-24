import {fetchAuthors,authorName,flag} from "./author-common-v205.js?v=2055";
import {getProjectIcon} from "./project-icon-registry.js?v=2055";
const config = window.P101_CONFIG || {};
const languages=["zh-Hant","en","ja"];
let galleryLanguage="zh-Hant";
try{const saved=localStorage.getItem("P101_language");if(languages.includes(saved))galleryLanguage=saved;}catch{}
document.documentElement.lang=galleryLanguage;
const sessionId = getOrCreateSessionId();
let loadedCounters = new Map();

function getOrCreateSessionId() {
  const key = "P101_SBI_SESSION_ID";
  let existing; try { existing = localStorage.getItem(key); } catch {}
  if (!existing) {
    existing = crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    try { localStorage.setItem(key, existing); } catch {}
  }
  return existing;
}

async function apiCall(action, payload = {}) {
  if (!config.SUPABASE_URL || !config.SUPABASE_ANON_KEY) {
    throw new Error("尚未設定 config.js，請由 config.sample.js 複製並填入 Supabase URL 與 anon key。");
  }

  const functionName = config.COUNTER_FUNCTION || "P101_increment_counter";
  const endpoint = `${config.SUPABASE_URL.replace(/\/$/, "")}/functions/v1/${functionName}`;

  const response = await fetch(endpoint, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${config.SUPABASE_ANON_KEY}`,
      "apikey": config.SUPABASE_ANON_KEY
    },
    body: JSON.stringify({ action, ...payload })
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok || data.error) {
    throw new Error(data.error || data.message || `HTTP ${response.status}`);
  }
  return data;
}

async function metricsCall(action,payload={}){
 const r=await fetch(config.SUPABASE_URL.replace(/\/$/,"")+"/functions/v1/P101-work-metrics",{method:"POST",headers:{apikey:config.SUPABASE_ANON_KEY,Authorization:"Bearer "+config.SUPABASE_ANON_KEY,"Content-Type":"application/json"},body:JSON.stringify({action,...payload})});
 const d=await r.json();if(!r.ok||d.error)throw Error("Metrics unavailable");return d;
}
function setMetricLines(n,views,adv){
 const a=document.createElement("span"),b=document.createElement("span");
 a.textContent=ui[galleryLanguage][5]+views;b.textContent="ADV: "+adv;
 n.querySelector(".metric-values").replaceChildren(a,b);
}
let metricsRequest=0;
let sortMode="code";
try{if(localStorage.getItem("P101_sort")==="adv")sortMode="adv";}catch{}
function sortCards(){
 for(const group of [document.getElementById("projectList"),document.getElementById("independentWorks"),...document.querySelectorAll(".student-strip")]){
 const nodes=[...group.children].filter(n=>n.matches(".gallery-row,.student-card"));
 nodes.sort((a,b)=>{const base=Number(a.dataset.order)-Number(b.dataset.order);if(sortMode==="code")return base;const score=n=>Number(n.querySelector("[data-metric-id]")?.dataset.adv??-1);return score(b)-score(a)||base;});
 for(const n of nodes)group.append(n);
 }
}
function fullCard(card,title){
 if(!title.hasAttribute("href"))return;
 const icon=card.querySelector(".cover-link");
 if(icon){const cover=document.createElement("div");cover.className=icon.className.replace(" cover-link","");cover.replaceChildren(...icon.childNodes);icon.replaceWith(cover);}
 card.classList.add("clickable-work");title.classList.add("stretched-work-link");
}
function sortLabels(){const l=({"zh-Hant":["排序","系列編號","ADV"],en:["Sort","Series code","ADV"],ja:["並び順","シリーズ番号","ADV"]})[galleryLanguage];document.getElementById("workSortLabel").textContent=l[0];const s=document.getElementById("workSort");s.options[0].textContent=l[1];s.options[1].textContent=l[2];}
function installSort(){const label=document.createElement("label");label.id="workSortLabel";label.htmlFor="workSort";const s=document.createElement("select");s.id="workSort";for(const v of ["code","adv"]){const o=document.createElement("option");o.value=v;s.append(o);}s.value=sortMode;s.addEventListener("change",()=>{sortMode=s.value;try{localStorage.setItem("P101_sort",sortMode);}catch{}sortCards();});document.getElementById("galleryView").after(label,s);sortLabels();}

let metricPanelSequence=0;
function metricNode(title,id,kind){
 const n=document.createElement("span");n.className="work-metrics";n.dataset.metricId=id;n.dataset.metricKind=kind;
 const panel=document.createElement("span");panel.className="metric-values";panel.id="metric-values-"+(++metricPanelSequence);panel.hidden=true;
 const button=document.createElement("button");button.type="button";button.className="metric-toggle";
 const labels=({"zh-Hant":["顯示作品統計","隱藏作品統計"],en:["Show work statistics","Hide work statistics"],ja:["作品の統計を表示","作品の統計を非表示"]})[galleryLanguage];
 function setExpanded(expanded){panel.hidden=!expanded;button.setAttribute("aria-expanded",String(expanded));button.setAttribute("aria-label",labels[expanded?1:0]);button.title=labels[expanded?1:0];}
 button.setAttribute("aria-controls",panel.id);setExpanded(false);
 const ns="http://www.w3.org/2000/svg",svg=document.createElementNS(ns,"svg"),path=document.createElementNS(ns,"path");
 svg.setAttribute("viewBox","0 0 24 24");svg.setAttribute("aria-hidden","true");svg.setAttribute("focusable","false");
 path.setAttribute("d","M4 20h16M7 16v-5M12 16V7M17 16V4");svg.append(path);button.append(svg);
 button.addEventListener("click",event=>{event.stopPropagation();setExpanded(panel.hidden);});
 n.append(button,panel);setMetricLines(n,"—","—");
 // The button is a sibling of the work link, never nested inside it.
 const line=document.createElement("div");line.className="work-title-line";title.before(line);line.append(title,n);
}
async function refreshMetrics(){
 const req=++metricsRequest;const d=await metricsCall("list");if(req!==metricsRequest)return;
 const maps={P:new Map(d.projects.map(x=>[x.project_code,x])),S:new Map(d.students.map(x=>[x.student_work_id,x]))};
 for(const n of document.querySelectorAll("[data-metric-id]")){
 const m=maps[n.dataset.metricKind].get(n.dataset.metricId);if(!m)continue;
 const days=m.first_published_on?Math.round((Date.parse(d.as_of)-Date.parse(m.first_published_on))/86400000)+1:0;
 const effectiveDays=n.dataset.metricKind==="S"?m.effective_days:days;
 const frozen=Boolean(n.closest(".is-unavailable"));
 const adv=Number.isFinite(effectiveDays)&&effectiveDays>0&&(!frozen||m.effective_days!=null)?(Number(m.view_count)/effectiveDays).toFixed(2):"—";
 if(adv==="—")delete n.dataset.adv;else n.dataset.adv=String(Number(m.view_count)/effectiveDays);
 setMetricLines(n,Number(m.view_count).toLocaleString(galleryLanguage),adv+(frozen&&adv!=="—"?" 🔒":""));
 }
 sortCards();
}
function normalizeProjects(projects = [], counters = []) {
  loadedCounters = new Map((counters || []).map(row => [row.counter_key, row.view_count]));
  return projects.map(project => ({
    ...project,
    versions: (project.versions || []).sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0))
  })).sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0));
}

function getLatestVersion(project) {
  return (project.versions || []).find(v => v.is_latest) || (project.versions || [])[0] || null;
}

function counterValue(counterKey) {
  const value = loadedCounters.get(counterKey);
  return Number(value || 0).toLocaleString(galleryLanguage);
}

function updateCounterDisplay(counterKeyValue, value) {
  loadedCounters.set(counterKeyValue, value);
  document.querySelectorAll("[data-counter]").forEach(el => { if(el.dataset.counter!==counterKeyValue)return;
    el.textContent = Number(value || 0).toLocaleString(galleryLanguage);
  });
}


function projectCover(code){const n=document.createElement("div");n.className="gallery-cover project-art";const svg=document.createElementNS("http://www.w3.org/2000/svg","svg");svg.setAttribute("viewBox","0 0 24 24");svg.setAttribute("aria-hidden","true");const path=document.createElementNS(svg.namespaceURI,"path");path.setAttribute("d",getProjectIcon(code));svg.append(path);const label=document.createElement("span");label.textContent=code;n.append(svg,label);return n;}
function renderProjects(projects) {
 const list=document.getElementById("projectList"); list.replaceChildren();
 const el=(tag,cls,txt)=>{const n=document.createElement(tag);n.className=cls;if(txt!=null)n.textContent=txt;return n;};
 const link=(v,label)=>{const n=el("a","project-title",label);try{const u=new URL(v.target_url);if(u.protocol!=="https:"||u.username||u.password)return n;n.href=u.href;n.target="_blank";n.rel="noopener noreferrer";n.dataset.trackLink="";n.dataset.counterKey=v.counter_key;}catch{}return n;};
 for(const p of projects.sort((a,b)=>a.project_code.localeCompare(b.project_code,undefined,{numeric:true}))){
 const row=el("article","gallery-row"), card=el("div","gallery-card"), latest=getLatestVersion(p);
 const cover=projectCover(p.project_code);const title=latest?link(latest,p.project_name):el("h3","",p.project_name);if(latest&&title.hasAttribute("href")){const iconLink=link(latest,p.project_name);iconLink.className=cover.className+" cover-link";iconLink.setAttribute("aria-label",p.project_name);iconLink.replaceChildren(...cover.childNodes);card.append(iconLink);}else card.append(cover);card.append(title,el("p","",p.short_description));
 metricNode(title,p.project_code,"P"); if(p.display_language&&p.display_language!=="und"){card.lang=p.display_language;if(p.display_language!==galleryLanguage)card.append(el("small","",ui[galleryLanguage][6]+p.display_language));}row.dataset.project=p.project_code;row.dataset.order=Number(p.project_code.slice(1));fullCard(card,title);row.append(card,el("div","student-strip"));list.append(row);
 }
 if(!projects.length)list.textContent=({"zh-Hant":"目前尚無作品",en:"No works yet",ja:"作品はまだありません"})[galleryLanguage];
}
let studentRequest=0;
async function loadStudentWorks(){
 const request=++studentRequest;
 const endpoint=config.SUPABASE_URL.replace(/\/$/,"")+"/rest/v1/rpc/P101_ListStudentWorksLocalized";
 const r=await fetch(endpoint,{method:"POST",headers:{apikey:config.SUPABASE_ANON_KEY,Authorization:"Bearer "+config.SUPABASE_ANON_KEY,"Content-Type":"application/json"},body:JSON.stringify({p_language:galleryLanguage})});
 if(!r.ok)throw Error("Student gallery unavailable");
 const works=await r.json();const authors=await fetchAuthors().catch(()=>[]);const lr=await fetch(config.SUPABASE_URL.replace(/\/$/,"")+"/rest/v1/rpc/P101_ListStudentLifecycle",{method:"POST",headers:{apikey:config.SUPABASE_ANON_KEY,Authorization:"Bearer "+config.SUPABASE_ANON_KEY,"Content-Type":"application/json"},body:"{}"});if(!lr.ok)throw Error("Lifecycle unavailable");const states=new Map((await lr.json()).map(x=>[x.student_work_id,x.is_unavailable]));if(request!==studentRequest)return;const independent=document.getElementById("independentWorks");
 const strips=new Map([...document.querySelectorAll(".gallery-row")].map(row=>[row.dataset.project,row.querySelector(".student-strip")]));
 independent.replaceChildren();for(const strip of strips.values())strip.replaceChildren();
 let studentOrder=0;
 for(const w of works){
 const parent=w.project_code?strips.get(w.project_code):independent;if(!parent)continue;
 const card=document.createElement("article");card.className="gallery-card student-card";card.dataset.order=w.student_code?Number(w.student_code.slice(1)):studentOrder++;const unavailable=states.get(w.student_work_id)===true;if(unavailable)card.classList.add("is-unavailable");
 const cover=document.createElement("div");cover.className="gallery-cover";cover.textContent=w.student_code||"Student\nWork";
 try{const u=new URL(w.thumbnail_url);if(u.protocol==="https:"&&!u.username&&!u.password){const img=document.createElement("img");img.src=u.href;img.alt="";img.loading="lazy";img.referrerPolicy="no-referrer";img.onerror=()=>img.remove();cover.append(img);}}catch{}
 const link=document.createElement("a");link.textContent=w.work_name;link.className="project-title";link.lang=w.display_language||w.original_language;
 try{if(unavailable||!states.has(w.student_work_id))throw Error();const u=new URL(w.target_url);if(u.protocol==="https:"&&!u.username&&!u.password){link.href=u.href;link.target="_blank";link.rel="noopener noreferrer";}}catch{}
 const author=document.createElement("p");author.textContent=w.author_name;const matches=authors.flatMap(a=>a.works.filter(x=>x.student_work_id===w.student_work_id).map(x=>({a,order:x.sort_order}))).sort((a,b)=>a.order-b.order);if(matches.length){author.replaceChildren();for(const {a} of matches){const item=document.createElement('span');item.style.cssText='display:inline-block;margin-inline-end:.5em';const f=flag(a,galleryLanguage);if(f)item.append(f);const al=document.createElement('a');al.href='authors.html#author-'+a.author_id;al.textContent=authorName(a,galleryLanguage);item.append(al);author.append(item);}}if(link.hasAttribute("href")){const iconLink=link.cloneNode(false);iconLink.className=cover.className+" cover-link";iconLink.setAttribute("aria-label",w.work_name);iconLink.replaceChildren(...cover.childNodes);card.append(iconLink);}else card.append(cover);card.append(link,author);if(link.lang!==galleryLanguage){const note=document.createElement("small");note.textContent=({"zh-Hant":"原文：","en":"Original: ","ja":"原文："}[galleryLanguage])+link.lang;card.append(note);}metricNode(link,w.student_work_id,"S");if(unavailable){const note=document.createElement("span");note.className="unavailable-label";note.textContent=({"zh-Hant":"已失效",en:"Unavailable",ja:"公開停止中"})[galleryLanguage];card.append(note);}else {fullCard(card,link);for(const a of card.querySelectorAll("a.project-title[href]"))a.addEventListener("click",()=>metricsCall("student-click",{student_work_id:w.student_work_id,session_id:sessionId}).then(refreshMetrics).catch(console.warn));}parent.append(card);
 }
 document.getElementById("independentSection").hidden=!independent.children.length;document.getElementById("studentStatus").textContent="";applySearch();
}
let projectRequest=0;
async function loadProjects() {
 const request=++projectRequest; ++studentRequest; const lang=galleryLanguage;
  const list = document.getElementById("projectList");
  try {
    const data = await apiCall("list_projects");
    if(request!==projectRequest)return;
    const projects = normalizeProjects(data.projects || [], data.counters || []);
    try {
      const r=await fetch(config.SUPABASE_URL.replace(/\/$/,"")+"/functions/v1/P101-project-texts",{method:"POST",headers:{apikey:config.SUPABASE_ANON_KEY,Authorization:"Bearer "+config.SUPABASE_ANON_KEY,"Content-Type":"application/json"},body:JSON.stringify({language:lang})});
      if(r.ok){const d=await r.json();const texts=new Map(d.projects.map(t=>[t.project_code,t]));for(const p of projects){const t=texts.get(p.project_code);if(t){p.project_name=t.project_name;p.short_description=t.short_description;p.display_language=t.display_language;}else p.display_language="und";}}
    }catch(e){console.warn("Localization unavailable",e);}
    if(request!==projectRequest)return;
    renderProjects(projects);
    bindTrackingLinks();
    applySearch();
    await refreshMetrics().catch(console.warn);try{await loadStudentWorks();await refreshMetrics().catch(console.warn);}catch(e){if(request!==projectRequest)return;console.warn(e);document.getElementById("independentWorks").replaceChildren();applySearch();document.getElementById("studentStatus").textContent=ui[galleryLanguage][3];}
  } catch (error) {
    if(request!==projectRequest)return;
    console.error("讀取學生作品失敗：", error);
    list.textContent = ({"zh-Hant":"讀取作品失敗",en:"Unable to load works",ja:"作品を読み込めません"})[galleryLanguage];
  }
}

async function incrementCounter(counterKeyValue, targetType) {
  const data = await apiCall("increment", {
    counter_key: counterKeyValue,
    target_type: targetType,
    referrer: document.referrer || null,
    session_id: sessionId
  });
  if (data.counter) updateCounterDisplay(data.counter.counter_key, data.counter.view_count);
}

function bindTrackingLinks() {
  document.querySelectorAll("[data-track-link]").forEach(link => {
    link.addEventListener("click", async event => {
      const url = link.getAttribute("href");
      const key = link.dataset.counterKey;
      if(key) incrementCounter(key, "version").then(refreshMetrics).catch(console.warn);
    });
  });
}

async function init() {
  await loadProjects();
  try {
    await incrementCounter("P101_MAIN_PAGE", "page");
  } catch (error) {
    console.warn("主頁點閱更新失敗：", error.message);
  }
}

let galleryView="card";
try{const saved=localStorage.getItem("P101_gallery_view");if(saved==="row"||saved==="card")galleryView=saved;}catch{}
function applyGalleryView(){
 const list=document.getElementById("projectList");list.dataset.view=galleryView;
 document.getElementById("independentWorks").dataset.view=galleryView;
 const labels=({"zh-Hant":["列式展覽","卡片展覽","顯示模式"],en:["Gallery View","Card View","Display mode"],ja:["リスト表示","カード表示","表示形式"]})[galleryLanguage];
 const group=document.getElementById("galleryView");group.setAttribute("aria-label",labels[2]);
 group.querySelectorAll("button").forEach((b,i)=>{b.textContent=labels[i];b.setAttribute("aria-pressed",String(b.dataset.view===galleryView));});
}
document.querySelectorAll("#galleryView button").forEach(b=>b.addEventListener("click",()=>{galleryView=b.dataset.view;try{localStorage.setItem("P101_gallery_view",galleryView);}catch{}applyGalleryView();}));
let series="all";
function applySearch(){const q=document.getElementById("gallerySearch").value.trim().toLocaleLowerCase();const matches=n=>n.textContent.toLocaleLowerCase().includes(q);for(const row of document.querySelectorAll(".gallery-row")){row.hidden=series==="S"||!matches(row);row.style.display=row.hidden?"none":"";}const cards=[...document.querySelectorAll("#independentWorks .student-card")];for(const card of cards){card.hidden=!matches(card);card.style.display=card.hidden?"none":"";}document.getElementById("independentSection").hidden=series==="P"||!cards.some(c=>!c.hidden);document.getElementById("projectList").hidden=series==="S";const empty=document.getElementById("galleryEmpty");empty.hidden=series!=="S"||cards.some(c=>!c.hidden);empty.textContent=({"zh-Hant":"目前沒有符合條件的 S 系列作品",en:"No matching S-series works",ja:"該当するSシリーズ作品はありません"})[galleryLanguage];}
document.querySelectorAll("#seriesFilter button").forEach(b=>b.addEventListener("click",()=>{series=b.dataset.series;document.querySelectorAll("#seriesFilter button").forEach(x=>x.setAttribute("aria-pressed",String(x===b)));applySearch();}));
document.getElementById("gallerySearch").addEventListener("input",applySearch);
const languageSelect=document.getElementById("galleryLanguage");
languageSelect.value=galleryLanguage;
const ui={
"zh-Hant":["搜尋作品","P 編號或作品名稱","S 系列獨立學生作品","學生作品暫未提供","歷史版本","點閱數：","顯示語言："],
en:["Search works","P code or work title","Independent student works (S series)","Student works unavailable","Version history","Views: ","Displayed language: "],
ja:["作品検索","P番号または作品名","独立学生作品（Sシリーズ）","学生作品を取得できません","更新履歴","閲覧数：","表示言語："]};
const fixedTranslations=[["a[href='authors.html']","作者名錄","Authors","作者名簿"],[".nav-links a[href='#projects']","實驗室作品與學生模擬實作","Lab Projects and Student Simulation Projects","研究室作品と学生の模擬実践"],[".nav-links a[href='#goals']","研究室目標","Mission","研究室の目標"],[".hero h1","好玩實驗室","SBI Lab","SBIラボ"],[".vision","來打造一個可參訪的好玩實驗室吧","Explore our open laboratory","見学できる楽しい研究室へ"],[".primary-btn","瀏覽實驗室作品與學生模擬實作","Browse lab and student projects","研究室作品と学生の模擬実践を見る"],["#projects .section-kicker","Lab & Student Projects","Lab & Student Projects","Lab & Student Projects"],["#projects h2","實驗室作品與學生模擬實作","Lab Projects and Student Simulation Projects","研究室作品と学生の模擬実践"],["#projects .section-note","探索實驗室的數位作品。","Explore our digital works.","デジタル作品を見る。"],["#goals h2","智慧商情研究室目標","SBI Lab mission","SBIラボの目標"],["a[href='admin.html']","管理登入","Admin login","管理者ログイン"]];
fixedTranslations.push(...[[".eyebrow","慈濟大學 · 智慧永續管理學院 · 經營管理學系","Tzu Chi University · Department of Business Management","慈済大学 · 経営管理学科"],[".formal-name p:first-child","智慧商情研究室","Smart Business Intelligence Lab","スマートビジネスインテリジェンス研究室"],["#labStaff","主持人：經管系林俊銘老師，顧問：資管系賴志明老師、醫管系胡凱揚老師","Director: Prof. Chun-Ming Lin · Advisors: Prof. Lai and Prof. Hu","研究室責任者：林俊銘 教員 · 顧問：賴志明 教員、胡凱揚 教員"],["#projects .section-kicker","數位作品","Digital Works","デジタル作品"],["#goals .section-kicker","研究室使命","Mission","研究室の使命"],[".goal-card:nth-child(1) p","管理智慧商情研究室","Manage the SBI Lab","研究室の運営"],[".goal-card:nth-child(2) p","管理智慧商店設備","Manage smart retail equipment","スマート店舗設備の管理"],[".goal-card:nth-child(3) p","設計開發商情專案，管理商情伺服器","Develop business intelligence projects and manage servers","ビジネスインテリジェンスの開発とサーバー管理"],[".goal-card:nth-child(4) p","協助經營管理學系專題製作或相關課程","Support student projects and business management courses","経営管理学科の課題研究と授業を支援"],[".goal-card:nth-child(5) p","參與智慧商情相關計畫或研究","Participate in business intelligence projects and research","関連プロジェクトと研究への参加"],["#pageCounterLabel","主網頁點閱：","Page views: ","ページ閲覧数："],["#footerInstitution","慈濟大學｜經營管理學系｜","Tzu Chi University | Department of Business Management | ","慈済大学｜経営管理学科｜"],["#footerLab","好玩實驗室","SBI Lab","SBIラボ"],["#footerQA","（驗收中）"," (under review)","（検証中）"],[".site-footer p:first-child","好玩實驗室｜智慧商情研究室｜Smart Business Intelligence Lab (SBI Lab)","Smart Business Intelligence Lab (SBI Lab)","SBIラボ｜スマートビジネスインテリジェンス研究室"]]);
function applyLanguage(){applyGalleryView();sortLabels();const labels=({"zh-Hant":["全部","P 系列","S 系列","作品分類"],en:["All","P series","S series","Work category"],ja:["すべて","Pシリーズ","Sシリーズ","作品分類"]})[galleryLanguage];document.querySelectorAll("#seriesFilter button").forEach((b,i)=>b.textContent=labels[i]);document.getElementById("seriesFilter").setAttribute("aria-label",labels[3]);document.title=({"zh-Hant":"好玩實驗室｜智慧商情研究室",en:"SBI Lab | Digital Works",ja:"SBIラボ｜デジタル作品"})[galleryLanguage];for(const [selector,...labels] of fixedTranslations){const node=document.querySelector(selector);if(node)node.textContent=labels[languages.indexOf(galleryLanguage)];}document.documentElement.lang=galleryLanguage;const t=ui[galleryLanguage];document.querySelector('label[for="gallerySearch"]').textContent=t[0];document.getElementById("gallerySearch").placeholder=t[1];document.querySelector("#independentSection h2").textContent=t[2];}
languageSelect.addEventListener("change",()=>{galleryLanguage=languageSelect.value;try{localStorage.setItem("P101_language",galleryLanguage);}catch{}applyLanguage();applySearch();loadProjects();});
installSort();
applyLanguage();
init();
