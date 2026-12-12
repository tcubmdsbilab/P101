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

function projectCover(code){const n=document.createElement("div");n.className="gallery-cover project-art";const motifs={P118:"map",P133:"map",P136:"map",P152:"map",P153:"chart",P115:"camera",P147:"stars",P137:"book",P142:"music"};n.dataset.motif=motifs[code]||"grid";const label=document.createElement("span");label.textContent=code;n.append(label);return n;}
function renderProjects(projects) {
 const list=document.getElementById("projectList"); list.replaceChildren();
 const el=(tag,cls,txt)=>{const n=document.createElement(tag);n.className=cls;if(txt!=null)n.textContent=txt;return n;};
 const link=(v,label)=>{const n=el("a","project-title",label);try{const u=new URL(v.target_url);if(u.protocol!=="https:"||u.username||u.password)return n;n.href=u.href;n.target="_blank";n.rel="noopener noreferrer";n.dataset.trackLink="";n.dataset.counterKey=v.counter_key;}catch{}return n;};
 for(const p of projects.sort((a,b)=>a.project_code.localeCompare(b.project_code,undefined,{numeric:true}))){
 const row=el("article","gallery-row"), card=el("div","gallery-card"), latest=getLatestVersion(p);
 card.append(projectCover(p.project_code),latest?link(latest,p.project_name):el("h3","",p.project_name),el("p","",p.short_description));
 const d=el("details","version-details");d.append(el("summary","",ui[galleryLanguage][4]));
 for(const v of p.versions){const r=el("div","version-row");r.append(link(v,v.version_label||v.version_code),el("span","",v.version_note));const c=el("strong","",counterValue(v.counter_key));c.dataset.counter=v.counter_key;r.append(c);d.append(r);}
 if(latest){const c=el("strong","",counterValue(latest.counter_key));c.dataset.counter=latest.counter_key;card.append(el("span","counter-label",ui[galleryLanguage][5]),c);} card.append(d);if(p.display_language){card.lang=p.display_language;if(p.display_language!==galleryLanguage)card.append(el("small","",ui[galleryLanguage][6]+p.display_language));}row.dataset.project=p.project_code;row.append(card,el("div","student-strip"));list.append(row);
 }
 if(!projects.length)list.textContent=({"zh-Hant":"目前尚無作品",en:"No works yet",ja:"作品はまだありません"})[galleryLanguage];
}
let studentRequest=0;
async function loadStudentWorks(){
 const request=++studentRequest;
 const endpoint=config.SUPABASE_URL.replace(/\/$/,"")+"/rest/v1/rpc/P101_ListStudentWorksLocalized";
 const r=await fetch(endpoint,{method:"POST",headers:{apikey:config.SUPABASE_ANON_KEY,Authorization:"Bearer "+config.SUPABASE_ANON_KEY,"Content-Type":"application/json"},body:JSON.stringify({p_language:galleryLanguage})});
 if(!r.ok)throw Error("Student gallery unavailable");
 const works=await r.json();if(request!==studentRequest)return;const independent=document.getElementById("independentWorks");
 const strips=new Map([...document.querySelectorAll(".gallery-row")].map(row=>[row.dataset.project,row.querySelector(".student-strip")]));
 independent.replaceChildren();for(const strip of strips.values())strip.replaceChildren();
 for(const w of works){
 const parent=w.project_code?strips.get(w.project_code):independent;if(!parent)continue;
 const card=document.createElement("article");card.className="gallery-card student-card";
 const cover=document.createElement("div");cover.className="gallery-cover";cover.textContent=w.student_code||"Student Work";
 try{const u=new URL(w.thumbnail_url);if(u.protocol==="https:"&&!u.username&&!u.password){const img=document.createElement("img");img.src=u.href;img.alt="";img.loading="lazy";img.referrerPolicy="no-referrer";img.onerror=()=>img.remove();cover.append(img);}}catch{}
 const link=document.createElement("a");link.textContent=w.work_name;link.className="project-title";link.lang=w.display_language||w.original_language;
 try{const u=new URL(w.target_url);if(u.protocol==="https:"&&!u.username&&!u.password){link.href=u.href;link.target="_blank";link.rel="noopener noreferrer";}}catch{}
 const author=document.createElement("p");author.textContent=w.author_name;card.append(cover,link,author);if(link.lang!==galleryLanguage){const note=document.createElement("small");note.textContent=({"zh-Hant":"原文：","en":"Original: ","ja":"原文："}[galleryLanguage])+link.lang;card.append(note);}parent.append(card);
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
    try{await loadStudentWorks();}catch(e){if(request!==projectRequest)return;console.warn(e);document.getElementById("independentWorks").replaceChildren();applySearch();document.getElementById("studentStatus").textContent=ui[galleryLanguage][3];}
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
      if(key) incrementCounter(key, "version").catch(console.warn);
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
const fixedTranslations=[[".nav-links a[href='#projects']","學生作品","Works","作品"],[".nav-links a[href='#goals']","研究室目標","Mission","研究室の目標"],[".hero h1","好玩實驗室","SBI Lab","SBIラボ"],[".vision","來打造一個可參訪的好玩實驗室吧","Explore our open laboratory","見学できる楽しい研究室へ"],[".primary-btn","瀏覽學生作品","Browse works","作品を見る"],["#projects h2","學生作品","Works","作品"],["#projects .section-note","探索實驗室的數位作品與歷史版本。","Explore digital works and their version history.","デジタル作品と更新履歴を見る。"],["#goals h2","智慧商情研究室目標","SBI Lab mission","SBIラボの目標"],["a[href='admin.html']","管理登入","Admin login","管理者ログイン"]];
fixedTranslations.push(...[[".eyebrow","慈濟大學 · 智慧永續管理學院 · 經營管理學系","Tzu Chi University · Department of Business Management","慈済大学 · 経営管理学科"],[".formal-name p:first-child","智慧商情研究室","Smart Business Intelligence Lab","スマートビジネスインテリジェンス研究室"],["#labStaff","主持人：經管系林俊銘老師，顧問：資管系賴志明老師、醫管系胡凱揚老師","Director: Prof. Chun-Ming Lin · Advisors: Prof. Lai and Prof. Hu","研究室責任者：林俊銘 教員 · 顧問：賴志明 教員、胡凱揚 教員"],["#projects .section-kicker","數位作品","Digital Works","デジタル作品"],["#goals .section-kicker","研究室使命","Mission","研究室の使命"],[".goal-card:nth-child(1) p","管理智慧商情研究室","Manage the SBI Lab","研究室の運営"],[".goal-card:nth-child(2) p","管理智慧商店設備","Manage smart retail equipment","スマート店舗設備の管理"],[".goal-card:nth-child(3) p","設計開發商情專案，管理商情伺服器","Develop business intelligence projects and manage servers","ビジネスインテリジェンスの開発とサーバー管理"],[".goal-card:nth-child(4) p","協助經營管理學系專題製作或相關課程","Support student projects and business management courses","経営管理学科の課題研究と授業を支援"],[".goal-card:nth-child(5) p","參與智慧商情相關計畫或研究","Participate in business intelligence projects and research","関連プロジェクトと研究への参加"],["#pageCounterLabel","主網頁點閱：","Page views: ","ページ閲覧数："],["#footerInstitution","慈濟大學｜經營管理學系｜","Tzu Chi University | Department of Business Management | ","慈済大学｜経営管理学科｜"],["#footerLab","好玩實驗室","SBI Lab","SBIラボ"],["#footerQA","（驗收中）"," (under review)","（検証中）"],[".site-footer p:first-child","好玩實驗室｜智慧商情研究室｜Smart Business Intelligence Lab (SBI Lab)","Smart Business Intelligence Lab (SBI Lab)","SBIラボ｜スマートビジネスインテリジェンス研究室"]]);
function applyLanguage(){const labels=({"zh-Hant":["全部","P 系列","S 系列","作品分類"],en:["All","P series","S series","Work category"],ja:["すべて","Pシリーズ","Sシリーズ","作品分類"]})[galleryLanguage];document.querySelectorAll("#seriesFilter button").forEach((b,i)=>b.textContent=labels[i]);document.getElementById("seriesFilter").setAttribute("aria-label",labels[3]);document.title=({"zh-Hant":"好玩實驗室｜智慧商情研究室",en:"SBI Lab | Digital Works",ja:"SBIラボ｜デジタル作品"})[galleryLanguage];for(const [selector,...labels] of fixedTranslations){const node=document.querySelector(selector);if(node)node.textContent=labels[languages.indexOf(galleryLanguage)];}document.documentElement.lang=galleryLanguage;const t=ui[galleryLanguage];document.querySelector('label[for="gallerySearch"]').textContent=t[0];document.getElementById("gallerySearch").placeholder=t[1];document.querySelector("#independentSection h2").textContent=t[2];}
languageSelect.addEventListener("change",()=>{galleryLanguage=languageSelect.value;try{localStorage.setItem("P101_language",galleryLanguage);}catch{}applyLanguage();applySearch();loadProjects();});
applyLanguage();
init();
