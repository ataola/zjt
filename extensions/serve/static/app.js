const token = new URLSearchParams(location.search).get('token');
const qs = token ? '?token=' + encodeURIComponent(token) : '';

const $ = (id) => document.getElementById(id);
let rows = [];
let seen = new Set();

function when(ts) {
  if (!ts) return '';
  const d = new Date(ts);
  if (isNaN(d)) return ts;
  return d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
}

function el(tag, cls, text) {
  const n = document.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined) n.textContent = text;
  return n;
}

function renderCards(s) {
  const c = s.counts || {};
  const cards = [
    ['Agents', (s.agents || []).length],
    ['Tasks running', c.task_running || 0],
    ['Tasks done', c.task_done || 0],
    ['Tasks failed', c.task_failed || 0],
    ['Leases held', c.leases_held || 0],
    ['Events', c.events || 0],
  ];
  const box = $('cards');
  box.textContent = '';
  for (const [label, value] of cards) {
    const card = el('div', 'card');
    card.appendChild(el('b', '', String(value)));
    card.appendChild(el('span', '', label));
    box.appendChild(card);
  }
}

function eventNode(ev) {
  const row = el('div', 'ev ' + (ev.kind || ''));
  row.dataset.text = [ev.kind, ev.agent, ev.node, ev.task, ev.scope, ev.note].join(' ').toLowerCase();
  row.appendChild(el('span', 't', when(ev.ts)));
  row.appendChild(el('span', 'n', ev.node || ''));
  const body = el('span');
  body.appendChild(el('span', 'k', ev.kind || ''));
  const detail = [ev.agent, ev.task, ev.note].filter(Boolean).join(' · ');
  body.appendChild(document.createTextNode(' ' + detail));
  row.appendChild(body);
  return row;
}

function applyFilter() {
  const needle = $('filter').value.trim().toLowerCase();
  for (const row of $('timeline').children) {
    if (!row.dataset) continue;
    row.hidden = needle !== '' && !row.dataset.text.includes(needle);
  }
}

function renderTimeline() {
  const box = $('timeline');
  box.textContent = '';
  if (!rows.length) {
    box.appendChild(el('p', 'empty', 'no events yet'));
    return;
  }
  for (const ev of rows.slice(0, 300)) box.appendChild(eventNode(ev));
  applyFilter();
}

function renderTable(id, list, cols) {
  const body = document.querySelector('#' + id + ' tbody');
  body.textContent = '';
  if (!list.length) {
    const tr = el('tr');
    const td = el('td', 'empty', 'nothing here yet');
    td.colSpan = cols;
    tr.appendChild(td);
    body.appendChild(tr);
    return;
  }
  for (const item of list) {
    const tr = el('tr');
    for (const [text, cls] of item) {
      tr.appendChild(el('td', cls || '', text));
    }
    body.appendChild(tr);
  }
}

function renderTasks(tasks) {
  renderTable('tasks', (tasks || []).map((t) => [
    [t.id, 'mono'],
    [t.state, 'state ' + (t.state || '')],
    [t.to, 'mono'],
    [t.goal || ''],
    [when(t.created)],
  ]), 5);
}

function renderLeases(leases) {
  renderTable('leases', (leases || []).map((l) => [
    [l.scope, 'mono'],
    [l.holder, 'mono'],
    [when(l.taken)],
    [l.left > 0 ? Math.round(l.left / 60) + ' min' : 'expired', l.left > 0 ? '' : 'state failed'],
  ]), 4);
}

function renderNodes(nodes) {
  renderTable('nodes', (nodes || []).map((n) => [
    [n.name || n.id, 'mono'],
    [when(n.last_seen)],
    [String(n.events)],
  ]), 3);
}

async function refresh() {
  try {
    const res = await fetch('/api/state' + qs, { cache: 'no-store' });
    if (!res.ok) throw new Error(res.status);
    const s = await res.json();
    $('demo-badge').hidden = !s.demo;
    $('generated').textContent = 'generated ' + when(s.generated) + (s.demo ? ' · sample data' : '');
    renderCards(s);
    renderTasks(s.tasks);
    renderLeases(s.leases);
    renderNodes(s.nodes);
    $('status').textContent = 'live';
    $('status').classList.add('live');
  } catch (e) {
    $('status').textContent = 'disconnected';
    $('status').classList.remove('live');
  }
}

async function loadEvents() {
  try {
    const res = await fetch('/api/events?limit=200' + (token ? '&token=' + encodeURIComponent(token) : ''), { cache: 'no-store' });
    const data = await res.json();
    for (const ev of (data.events || []).slice().reverse()) {
      const key = [ev.ts, ev.kind, ev.agent, ev.task].join('|');
      if (seen.has(key)) continue;
      seen.add(key);
      rows.unshift(ev);
    }
    renderTimeline();
  } catch (e) { /* the state poll will surface the problem */ }
}

function connect() {
  const es = new EventSource('/events' + qs);
  es.onmessage = (msg) => {
    let ev;
    try { ev = JSON.parse(msg.data); } catch (e) { return; }
    const key = [ev.ts, ev.kind, ev.agent, ev.task].join('|');
    if (!seen.has(key)) {
      seen.add(key);
      rows.unshift(ev);
      renderTimeline();
    }
  };
  es.onerror = () => {
    $('status').textContent = 'reconnecting…';
    $('status').classList.remove('live');
  };
}

$('filter').addEventListener('input', applyFilter);
refresh();
loadEvents();
connect();
setInterval(refresh, 2000);