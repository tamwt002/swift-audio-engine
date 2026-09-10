// ConsolePage.swift
//
// A single self-contained HTML page (no external assets) served at "/" as
// a retro terminal-style status console: live level meter over the
// existing WebSocket stream, playback/recording status and a scrolling
// log of captured tracks over the /status endpoint.

enum ConsolePage {
    static let html = #"""
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <title>mac-audio-engine :: console</title>
    <style>
      :root {
        --green: #33ff66;
        --green-dim: #1a8f3a;
        --bg: #030a04;
        --red: #ff4433;
      }
      * { box-sizing: border-box; }
      html, body {
        margin: 0;
        height: 100%;
        background: var(--bg);
        color: var(--green);
        font-family: "SF Mono", Menlo, "Courier New", monospace;
      }
      body {
        padding: 24px;
        position: relative;
        overflow-x: hidden;
        text-shadow: 0 0 4px rgba(51,255,102,0.55), 0 0 1px rgba(51,255,102,0.9);
      }
      body::before {
        content: "";
        position: fixed;
        inset: 0;
        pointer-events: none;
        background: repeating-linear-gradient(
          to bottom,
          rgba(0,0,0,0) 0px,
          rgba(0,0,0,0) 2px,
          rgba(0,0,0,0.25) 3px
        );
        mix-blend-mode: multiply;
      }
      body::after {
        content: "";
        position: fixed;
        inset: 0;
        pointer-events: none;
        background: radial-gradient(ellipse at center, rgba(0,0,0,0) 60%, rgba(0,0,0,0.55) 100%);
      }
      .wrap { max-width: 720px; margin: 0 auto; }
      .title {
        font-size: 15px;
        letter-spacing: 2px;
        border-bottom: 1px solid var(--green-dim);
        padding-bottom: 10px;
        margin-bottom: 18px;
        display: flex;
        justify-content: space-between;
      }
      .cursor {
        display: inline-block;
        width: 9px;
        height: 15px;
        background: var(--green);
        margin-left: 6px;
        animation: blink 1s steps(1) infinite;
        vertical-align: -2px;
      }
      @keyframes blink { 50% { opacity: 0; } }
      .row {
        display: flex;
        gap: 10px;
        margin: 6px 0;
        font-size: 13px;
        letter-spacing: 0.5px;
      }
      .label { color: var(--green-dim); min-width: 150px; }
      .value.rec { color: var(--red); text-shadow: 0 0 6px rgba(255,68,51,0.8); }
      .value.idle { color: var(--green-dim); }
      .meter {
        white-space: pre;
        font-size: 13px;
        line-height: 1.4;
      }
      .log {
        margin-top: 20px;
        border-top: 1px solid var(--green-dim);
        padding-top: 12px;
        font-size: 12px;
        max-height: 320px;
        overflow-y: auto;
      }
      .log div { padding: 2px 0; opacity: 0.9; }
      .log div::before { content: "> "; color: var(--green-dim); }
      .empty { color: var(--green-dim); }
      ::-webkit-scrollbar { width: 8px; }
      ::-webkit-scrollbar-thumb { background: var(--green-dim); }
    </style>
    </head>
    <body>
    <div class="wrap">
      <div class="title">
        <span>MAC-AUDIO-ENGINE // AUTO-RECORD CONSOLE<span class="cursor"></span></span>
      </div>

      <div class="row"><span class="label">STATUS</span><span class="value" id="status">-- CONNECTING --</span></div>
      <div class="row"><span class="label">NOW PLAYING</span><span class="value" id="track">-- NO SIGNAL --</span></div>
      <div class="row"><span class="label">CURRENT FILE</span><span class="value" id="file">--</span></div>
      <div class="row"><span class="label">LEVEL</span><span class="value meter" id="meter">[----------------------------------------] --.- dBFS</span></div>
      <div class="row"><span class="label">TRACKS CAPTURED</span><span class="value" id="count">0</span></div>

      <div class="log" id="log"><div class="empty">waiting for playback…</div></div>
    </div>

    <script>
      const statusEl = document.getElementById('status');
      const trackEl = document.getElementById('track');
      const fileEl = document.getElementById('file');
      const meterEl = document.getElementById('meter');
      const countEl = document.getElementById('count');
      const logEl = document.getElementById('log');

      let knownFiles = [];

      function renderMeter(dbfs) {
        const width = 40;
        const pct = Math.max(0, Math.min(1, (dbfs + 60) / 60));
        const filled = Math.round(pct * width);
        const bar = '█'.repeat(filled) + '-'.repeat(width - filled);
        meterEl.textContent = `[${bar}] ${dbfs.toFixed(1)} dBFS`;
      }

      function connectSocket() {
        const ws = new WebSocket(`ws://${location.hostname}:17891`);
        ws.onmessage = (event) => {
          try {
            const data = JSON.parse(event.data);
            if (typeof data.level === 'number') renderMeter(data.level);
          } catch (e) {}
        };
        ws.onclose = () => setTimeout(connectSocket, 1500);
        ws.onerror = () => ws.close();
      }

      async function pollStatus() {
        try {
          const res = await fetch('/status');
          const data = await res.json();

          if (data.isRecording) {
            statusEl.textContent = '● RECORDING';
            statusEl.className = 'value rec';
          } else if (data.isPlaying) {
            statusEl.textContent = '● PLAYING';
            statusEl.className = 'value rec';
          } else {
            statusEl.textContent = '○ STANDBY';
            statusEl.className = 'value idle';
          }

          trackEl.textContent = data.currentTrack || '-- NO SIGNAL --';
          fileEl.textContent = data.currentFile || '--';
          countEl.textContent = data.recordedCount ?? 0;

          const files = data.recentFiles || [];
          if (files.length && files.join('|') !== knownFiles.join('|')) {
            knownFiles = files;
            logEl.innerHTML = '';
            files.forEach((f) => {
              const div = document.createElement('div');
              div.textContent = `captured: ${f}`;
              logEl.prepend(div);
            });
          } else if (!files.length && !knownFiles.length) {
            logEl.innerHTML = '<div class="empty">waiting for playback…</div>';
          }
        } catch (e) {
          statusEl.textContent = '-- DISCONNECTED --';
          statusEl.className = 'value idle';
        }
      }

      connectSocket();
      pollStatus();
      setInterval(pollStatus, 1000);
    </script>
    </body>
    </html>
    """#
}
