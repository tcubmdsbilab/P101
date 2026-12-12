const config = window.P101_CONFIG || {};
const sessionId = getOrCreateSessionId();
let loadedCounters = new Map();

function getOrCreateSessionId() {
  const key = "P101_SBI_SESSION_ID";
  let existing = localStorage.getItem(key);
  if (!existing) {
    existing = crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    localStorage.setItem(key, existing);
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
  return Number(value || 0).toLocaleString("zh-Hant-TW");
}

function updateCounterDisplay(counterKeyValue, value) {
  loadedCounters.set(counterKeyValue, value);
  document.querySelectorAll("[data-counter]").forEach(el => { if(el.dataset.counter!==counterKeyValue)return;
    el.textContent = Number(value || 0).toLocaleString("zh-Hant-TW");
  });
}

function renderProjects(projects) {
 const list=document.getElementById("projectList"); list.replaceChildren();
 const el=(tag,cls,txt)=>{const n=document.createElement(tag);n.className=cls;if(txt!=null)n.textContent=txt;return n;};
 const link=(v,label)=>{const n=el("a","project-title",label);try{const u=new URL(v.target_url);if(u.protocol!=="https:")return n;n.href=u.href;n.target="_blank";n.rel="noopener noreferrer";n.dataset.trackLink="";n.dataset.counterKey=v.counter_key;}catch{}return n;};
 for(const p of projects.sort((a,b)=>a.project_code.localeCompare(b.project_code,undefined,{numeric:true}))){
 const row=el("article","gallery-row"), card=el("div","gallery-card"), latest=getLatestVersion(p);
 card.append(el("div","gallery-cover",p.project_code),latest?link(latest,p.project_name):el("h3","",p.project_name),el("p","",p.short_description));
 const d=el("details","version-details");d.append(el("summary","","歷史版本 / Versions"));
 for(const v of p.versions){const r=el("div","version-row");r.append(link(v,v.version_label||v.version_code),el("span","",v.version_note));const c=el("strong","",counterValue(v.counter_key));c.dataset.counter=v.counter_key;r.append(c);d.append(r);}
 if(latest){const c=el("strong","",counterValue(latest.counter_key));c.dataset.counter=latest.counter_key;card.append(el("span","counter-label","點閱數："),c);} card.append(d);row.append(card,el("div","student-strip"));list.append(row);
 }
 if(!projects.length)list.textContent="目前尚無作品 / No works / 作品なし";
}
async function loadProjects() {
  const list = document.getElementById("projectList");
  try {
    const data = await apiCall("list_projects");
    const projects = normalizeProjects(data.projects || [], data.counters || []);
    renderProjects(projects);
    bindTrackingLinks();
  } catch (error) {
    console.error("讀取學生作品失敗：", error);
    list.textContent = "讀取作品失敗 / Unable to load works / 読み込み失敗";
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

document.getElementById("gallerySearch")?.addEventListener("input",e=>{const q=e.target.value.trim().toLowerCase();document.querySelectorAll(".gallery-row").forEach(row=>{row.hidden=!row.textContent.toLowerCase().includes(q);row.style.display=row.hidden?"none":"";});});
init();
