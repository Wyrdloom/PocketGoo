"use strict"
/* The page for an address with nothing at it: our goo looks up and down for it. `appNotFoundHtml` in appConfig.json shows it.
   What's inside it goes under the goo, for links to somewhere there is something. */
webui.define('app-lost', {
    shadowTemplate: `
<svg viewBox="0 0 512 512" role="img" aria-label="A red goo in a blue pocket, looking around">
<defs>
<radialGradient id="goo" gradientUnits="userSpaceOnUse" cx="200" cy="96" r="300"><stop offset="0" stop-color="#ff7468"/><stop offset="0.45" stop-color="#e8302f"/><stop offset="1" stop-color="#c01424"/></radialGradient>
<linearGradient id="pocket" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2f8fe0"/><stop offset="1" stop-color="#0b5aa6"/></linearGradient>
</defs>
<g stroke-linejoin="round" stroke-linecap="round">
<g class="body">
<path d="M102 330C88 140 152 34 262 34S426 140 410 330Z" fill="url(#goo)" stroke="#2a1a26" stroke-width="16"/>
<path d="M160 118C178 88 204 72 232 68" fill="none" stroke="#ffd2cc" stroke-width="18"/>
<circle cx="140" cy="154" r="9" fill="#ffd2cc"/>
<g class="eyes">
<g stroke="#2a1a26" stroke-width="12" fill="#fff"><ellipse cx="204" cy="164" rx="42" ry="48"/><ellipse cx="310" cy="164" rx="42" ry="48"/></g>
<g class="look"><g fill="#2a1a26"><ellipse cx="204" cy="166" rx="21" ry="25"/><ellipse cx="310" cy="166" rx="21" ry="25"/></g><g fill="#fff"><circle cx="212" cy="156" r="8"/><circle cx="318" cy="156" r="8"/></g></g>
</g>
<path d="M168 96L212 84M346 96L302 84" fill="none" stroke="#2a1a26" stroke-width="11"/>
<ellipse cx="257" cy="246" rx="15" ry="18" fill="#2a1a26"/>
</g>
<path d="M62 262H450V356C450 430 366 470 256 494C146 470 62 430 62 356Z" fill="url(#pocket)" stroke="#2a1a26" stroke-width="16"/>
<path d="M88 330V356C88 410 158 442 256 465C354 442 424 410 424 356V330" fill="none" stroke="#bfe0ff" stroke-width="7" stroke-dasharray="20 15"/>
<path d="M54 256H458V286Q458 298 446 298H66Q54 298 54 286Z" fill="#53a9f0" stroke="#2a1a26" stroke-width="16"/>
<text x="256" y="405" text-anchor="middle" font-size="92" font-weight="800" fill="#fff">404</text>
</g>
</svg>
<h2>This page slipped out of our pocket</h2>
<p>We looked everywhere, and there's nothing at this address. The games are all still here, though.</p>
<div class="links"><slot></slot></div>
<style type="text/css">
:host { display:flex; flex-direction:column; align-items:center; gap:10px; padding:24px 16px 32px; text-align:center; }
svg { width:min(300px, 66vw); height:auto; overflow:visible; font-family:var(--font-family, inherit); }
h2 { margin:8px 0 0; font-size:clamp(1.4em, 5vw, 2em); line-height:1.15; color:var(--color-heading, inherit); }
p { max-width:34em; margin:0; }
.links { display:flex; flex-wrap:wrap; justify-content:center; gap:10px; margin-top:10px; }
.body { transform-box:fill-box; transform-origin:50% 100%; animation:peek 6s ease-in-out infinite; }
.eyes { transform-box:fill-box; transform-origin:50% 50%; animation:blink 4.3s linear infinite; }
.look { animation:look 6s ease-in-out infinite; }
@keyframes peek { 0%, 100% { transform:none; } 20%, 32% { transform:translateX(-8px) rotate(-5deg) scale(1.02, 0.98); } 44% { transform:scale(1.05, 0.93); } 56%, 70% { transform:translateX(8px) rotate(5deg) scale(0.98, 1.03); } 84% { transform:scale(1.03, 0.96); } }
@keyframes look { 0%, 100% { transform:none; } 18%, 34% { transform:translate(-17px, 6px); } 44% { transform:translate(0, 12px); } 56%, 72% { transform:translate(17px, -8px); } }
@keyframes blink { 0%, 93%, 100% { transform:none; } 96% { transform:scaleY(0.08); } }
@media (prefers-reduced-motion:reduce) { .body, .eyes, .look { animation:none; } }
</style>
`
});
