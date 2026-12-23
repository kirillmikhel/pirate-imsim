#!/bin/bash
# Repack build/web for hosts that cap a file at 32 MB: the engine is cut in two and joined again while loading.
cd "$(dirname "$0")/.."
rm -rf build/split; cp -r build/web build/split; cd build/split
split -b 24M -d -a 1 index.wasm engine. && rm index.wasm && for f in engine.?; do mv $f ${f/./}.wasm; done
python3 - <<'P'
s = open("index.html").read()
join = """<script>
{ const real = window.fetch.bind(window);
  window.fetch = async (u, o) => {
    if (!String(u.url || u).endsWith("index.wasm")) return real(u, o);
    const parts = ["engine0.wasm", "engine1.wasm"].map(p => real(p));
    const body = new ReadableStream({ async start(c) {
      try { for (const p of parts) { const r = (await p).body.getReader(); for (;;) { const { done, value } = await r.read(); if (done) break; c.enqueue(value); } } c.close(); }
      catch (e) { c.error(e); } } });
    return new Response(body, { headers: { "Content-Type": "application/wasm" } });
  };
}
</script>
"""
i = s.index("<script")
s = s[:i] + join + s[i:]
meta = '''<meta name="claude:search" content="A playable 3D pirate stealth and sailing game prototype for keyboard and mouse. One moonlit night: sail a sloop to an anchored prison ship, free the prisoner, and escape a hunting frigate.">'''
s = s.replace("<head>", "<head>\n\t\t" + meta, 1)
open("index.html", "w").write(s)
P
ls -la
