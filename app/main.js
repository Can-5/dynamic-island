const { app, BrowserWindow, screen, ipcMain } = require('electron');
const path = require('path');
const os = require('os');
const fs = require('fs/promises');
const { execFile } = require('child_process');

function execFileAsync(cmd, args, timeout = 1500) {
  return new Promise((resolve) => {
    execFile(cmd, args, { timeout }, (err, stdout) => resolve(err ? null : (stdout || '').trim()));
  });
}

function cpuTimes() {
  let idle = 0;
  let total = 0;
  for (const c of os.cpus()) {
    const t = c.times;
    idle += t.idle;
    total += t.user + t.nice + t.sys + t.irq + t.idle;
  }
  return { idle, total };
}

async function cpuPercent() {
  const a = cpuTimes();
  await new Promise((r) => setTimeout(r, 300));
  const b = cpuTimes();
  const dt = b.total - a.total;
  const di = b.idle - a.idle;
  if (dt <= 0) return null;
  return Math.round((1 - di / dt) * 100);
}

async function cpuTemp() {
  try {
    const base = '/sys/class/thermal';
    const zones = (await fs.readdir(base)).filter((z) => z.startsWith('thermal_zone')).sort();
    let fallback = null;
    for (const z of zones) {
      try {
        const type = (await fs.readFile(path.join(base, z, 'type'), 'utf8')).trim();
        const raw = parseInt((await fs.readFile(path.join(base, z, 'temp'), 'utf8')).trim(), 10);
        if (!raw) continue;
        const val = raw / 1000;
        if (/cpu|x86|package|core/i.test(type)) return Math.round(val);
        if (fallback == null) fallback = Math.round(val);
      } catch (e) { /* next zone */ }
    }
    return fallback;
  } catch (e) {
    return null;
  }
}

async function gpuTemp() {
  const out = await execFileAsync('nvidia-smi', ['--query-gpu=temperature.gpu', '--format=csv,noheader,nounits']);
  if (out) {
    const n = parseInt(out, 10);
    if (!isNaN(n)) return n;
  }
  try {
    const drm = '/sys/class/drm';
    const cards = (await fs.readdir(drm)).filter((c) => /^card\d+$/.test(c));
    for (const c of cards) {
      const hwmonDir = path.join(drm, c, 'device', 'hwmon');
      const subs = await fs.readdir(hwmonDir).catch(() => []);
      for (const s of subs) {
        try {
          const raw = parseInt((await fs.readFile(path.join(hwmonDir, s, 'temp1_input'), 'utf8')).trim(), 10);
          if (raw) return Math.round(raw / 1000);
        } catch (e) { /* next hwmon */ }
      }
    }
  } catch (e) { /* no hwmon */ }
  return null;
}

async function latestDownloads() {
  const candidates = [path.join(os.homedir(), 'İndirilenler'), path.join(os.homedir(), 'Downloads')];
  for (const dir of candidates) {
    try {
      const names = await fs.readdir(dir);
      const items = [];
      for (const n of names) {
        try {
          const st = await fs.stat(path.join(dir, n));
          if (st.isFile()) items.push({ name: n, sizeMB: Math.round((st.size / 1048576) * 10) / 10, mtime: st.mtimeMs });
        } catch (e) { /* skip */ }
      }
      items.sort((a, b) => b.mtime - a.mtime);
      return items.slice(0, 3).map(({ name, sizeMB }) => ({ name, sizeMB }));
    } catch (e) { /* try next dir */ }
  }
  return [];
}

async function nowPlaying() {
  const title = await execFileAsync('playerctl', ['metadata', '--format', '{{title}}'], 900);
  if (!title) return null;
  const artist = await execFileAsync('playerctl', ['metadata', '--format', '{{artist}}'], 900);
  return { title, artist: artist || '' };
}

async function collectStats() {
  const [cpuPct, ct, gt, dls, np] = await Promise.all([
    cpuPercent(), cpuTemp(), gpuTemp(), latestDownloads(), nowPlaying(),
  ]);
  const total = os.totalmem();
  const used = total - os.freemem();
  return {
    ramPct: Math.round((used / total) * 100),
    ramUsedGB: Math.round((used / 1073741824) * 10) / 10,
    ramTotalGB: Math.round((total / 1073741824) * 10) / 10,
    cpuPct,
    cpuTemp: ct,
    gpuTemp: gt,
    downloads: dls,
    nowPlaying: np,
  };
}

ipcMain.handle('di:get-stats', async () => {
  try {
    return await collectStats();
  } catch (e) {
    return null;
  }
});

function createWindow() {
  const { width: screenWidth } = screen.getPrimaryDisplay().workAreaSize;
  const winWidth = 420;

  const win = new BrowserWindow({
    width: winWidth,
    height: 260,
    x: Math.round((screenWidth - winWidth) / 2),
    y: 0,
    frame: false,
    transparent: true,
    resizable: false,
    alwaysOnTop: true,
    skipTaskbar: true,
    hasShadow: false,
    fullscreenable: false,
    show: false,
    webPreferences: {
      contextIsolation: true,
      nodeIntegration: false,
      preload: path.join(__dirname, 'preload.js'),
    },
  });

  win.loadFile(path.join(__dirname, 'index.html'), { query: { notch: '1' } });
  win.once('ready-to-show', () => win.show());
  win.setAlwaysOnTop(true, 'screen-saver');
}

app.whenReady().then(createWindow);

app.on('window-all-closed', () => {
  app.quit();
});

app.on('activate', () => {
  if (BrowserWindow.getAllWindows().length === 0) createWindow();
});
