# PlayArena.jl - Pure-Julia Therapy.jl Reactive Island + Full MW2 UI/UX + WebGPU 3D Viewport & HUD

const _SVG_CHEV_RIGHT = """<svg class="ico-chev" viewBox="0 0 12 12" fill="none" aria-hidden="true"><path d="M3.5 2L8.5 6L3.5 10" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>"""

const _SVG_PRESTIGE_CREST = """<svg class="ico-crest" viewBox="0 0 28 28" fill="none" aria-hidden="true"><polygon points="14,2.5 17.3,9.6 25,10.6 19.3,15.9 20.8,23.5 14,19.7 7.2,23.5 8.7,15.9 3,10.6 10.7,9.6" stroke="currentColor" stroke-width="1.6" fill="currentColor" fill-opacity="0.22" stroke-linejoin="round"/><circle cx="14" cy="14" r="2.3" fill="currentColor"/></svg>"""

const _SVG_DPAD_CROSS = """<svg class="ico-dpad" viewBox="0 0 28 28" fill="none" aria-hidden="true"><path d="M11 4H17V11H24V17H17V24H11V17H4V11H11V4Z" stroke="currentColor" stroke-width="1.6" fill="currentColor" fill-opacity="0.14" stroke-linejoin="round"/><circle cx="14" cy="14" r="1.8" fill="currentColor" fill-opacity="0.65"/></svg>"""

const _SVG_PERK_1 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><path d="M11.5 2.5L4.5 11H10L8.5 17.5L15.5 9H10L11.5 2.5Z" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" fill="currentColor" fill-opacity="0.18"/></svg>"""

const _SVG_PERK_2 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><path d="M4 13.5L10 7.5L16 13.5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/><path d="M6.5 9L10 5.5L13.5 9" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" opacity="0.72"/></svg>"""

const _SVG_PERK_3 = """<svg class="ico-perk" viewBox="0 0 20 20" fill="none" aria-hidden="true"><circle cx="10" cy="10" r="5.5" stroke="currentColor" stroke-width="1.5"/><line x1="10" y1="2.5" x2="10" y2="5.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="10" y1="14.5" x2="10" y2="17.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="2.5" y1="10" x2="5.5" y2="10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><line x1="14.5" y1="10" x2="17.5" y2="10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/><circle cx="10" cy="10" r="1.4" fill="currentColor"/></svg>"""

const _SVG_UAV_ICO = """<svg class="streak-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><circle cx="8" cy="8" r="5.5" stroke="currentColor" stroke-width="1.3" opacity="0.7"/><path d="M8 8L12 4.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/><circle cx="8" cy="8" r="1.5" fill="currentColor"/></svg>"""

const _SVG_STRIKE_ICO = """<svg class="streak-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="M8 2.2V13.8M2.2 8H13.8" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" opacity="0.75"/><circle cx="8" cy="8" r="3.6" stroke="currentColor" stroke-width="1.3"/></svg>"""

const _SVG_HARRIER_ICO = """<svg class="streak-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="M8 2L10 6.8L14.5 9.2L14 10.6L9.8 9.6L9.3 13.5L11.2 14.3V15H4.8V14.3L6.7 13.5L6.2 9.6L2 10.6L1.5 9.2L6 6.8L8 2Z" stroke="currentColor" stroke-width="1.15" stroke-linejoin="round" fill="currentColor" fill-opacity="0.2"/></svg>"""

const _SVG_FRAG_ICO = """<svg class="hud-equip-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><path d="M7 2.2H9.5L11 3.8" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/><rect x="6.5" y="3.5" width="3" height="2" rx="0.6" stroke="currentColor" stroke-width="1.1"/><circle cx="8" cy="9.8" r="4.4" stroke="currentColor" stroke-width="1.3" fill="currentColor" fill-opacity="0.18"/><path d="M4.2 9.8H11.8M8 5.6V14" stroke="currentColor" stroke-width="0.9" opacity="0.65"/></svg>"""

const _SVG_STUN_ICO = """<svg class="hud-equip-ico" viewBox="0 0 16 16" fill="none" aria-hidden="true"><rect x="5.4" y="4.2" width="5.2" height="9.2" rx="1.6" stroke="currentColor" stroke-width="1.3" fill="currentColor" fill-opacity="0.18"/><path d="M6.8 2.2H9.8L11 3.6" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/><line x1="5.6" y1="7.2" x2="10.4" y2="7.2" stroke="currentColor" stroke-width="1.0"/><line x1="5.6" y1="10.4" x2="10.4" y2="10.4" stroke="currentColor" stroke-width="1.0"/></svg>"""

const _SVG_HURT_ARC = """<svg class="hurt-arc-svg" viewBox="0 0 180 180" fill="none" aria-hidden="true"><path d="M54 22 A76 76 0 0 1 126 22" stroke="currentColor" stroke-width="5.5" stroke-linecap="round"/><path d="M64 28 A68 68 0 0 1 116 28" stroke="currentColor" stroke-width="2" stroke-linecap="round" opacity="0.5"/></svg>"""

# Map 0: Oil Yard Architectural Blueprint
const _SVG_OILYARD_BLUEPRINT = """<svg class="map-blueprint-svg" viewBox="0 0 260 124" fill="none" role="img" aria-label="Oil Yard tactical overhead blueprint">
  <defs>
    <pattern id="oy-grid" width="12" height="12" patternUnits="userSpaceOnUse">
      <path d="M 12 0 L 0 0 0 12" stroke="#f2ece1" stroke-opacity="0.06" stroke-width="0.7"/>
    </pattern>
  </defs>
  <rect width="260" height="124" fill="#17130f"/>
  <rect width="260" height="124" fill="url(#oy-grid)"/>
  <path d="M12 16V10H18M248 16V10H242M12 108V114H18M248 108V114H242" stroke="#cf9f56" stroke-opacity="0.38" stroke-width="1"/>
  <line x1="78" y1="63" x2="66" y2="63" stroke="#f2ece1" stroke-opacity="0.18" stroke-width="0.8"/>
  <line x1="182" y1="63" x2="194" y2="63" stroke="#f2ece1" stroke-opacity="0.18" stroke-width="0.8"/>
  <rect x="78" y="11" width="104" height="104" fill="#231d17" fill-opacity="0.72" stroke="#f2ece1" stroke-opacity="0.58" stroke-width="1.4"/>
  <rect x="80.5" y="13.5" width="99" height="99" stroke="#cf9f56" stroke-opacity="0.18" stroke-width="0.7"/>
  <rect x="84.2" y="18.2" width="15.4" height="13.4" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.5" stroke-width="0.9"/>
  <rect x="89.5" y="30.6" width="3.7" height="13.4" fill="#cf9f56" fill-opacity="0.28" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>
  <rect x="93.2" y="28.4" width="71.0" height="3.4" fill="#cf9f56" fill-opacity="0.30" stroke="#cf9f56" stroke-opacity="0.82" stroke-width="0.8"/>
  <rect x="128.4" y="31.5" width="3.2" height="23.2" fill="#cf9f56" fill-opacity="0.26" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>
  <rect x="89.7" y="45.8" width="7.5" height="16.0" fill="#7b91cf" fill-opacity="0.30" stroke="#9a8fcf" stroke-opacity="0.82" stroke-width="0.9"/>
  <rect x="89.6" y="66.1" width="7.7" height="16.5" fill="#7b91cf" fill-opacity="0.14" stroke="#9a8fcf" stroke-opacity="0.82" stroke-width="0.9" stroke-dasharray="2.4 1.6"/>
  <line x1="93.4" y1="67.5" x2="93.4" y2="81.2" stroke="#f2ece1" stroke-opacity="0.28" stroke-width="0.7" stroke-dasharray="1.6 1.6"/>
  <rect x="85.7" y="97.6" width="18.5" height="7.0" fill="#66ad7b" fill-opacity="0.24" stroke="#66ad7b" stroke-opacity="0.72" stroke-width="0.9"/>
  <rect x="83.6" y="88.1" width="6.2" height="4.4" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.4" stroke-width="0.8"/>
  <rect x="110.7" y="85.8" width="10.8" height="7.0" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.52" stroke-width="0.9"/>
  <rect x="124.9" y="87.8" width="11.3" height="9.0" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="1"/>
  <rect x="140.5" y="85.8" width="7.7" height="4.9" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.65" stroke-width="0.8"/>
  <rect x="143.5" y="73.5" width="4.9" height="5.7" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>
  <circle cx="167.6" cy="100.3" r="4.1" fill="#3a3228" stroke="#cf9f56" stroke-opacity="0.85" stroke-width="1"/>
  <circle cx="167.6" cy="100.3" r="1.4" fill="#cf9f56" fill-opacity="0.55"/>
  <circle cx="167.6" cy="90.3" r="4.1" fill="#3a3228" stroke="#cf9f56" stroke-opacity="0.85" stroke-width="1"/>
  <circle cx="167.6" cy="90.3" r="1.4" fill="#cf9f56" fill-opacity="0.55"/>
  <rect x="149.7" y="96.5" width="13.1" height="5.0" rx="1.2" fill="#d57f7f" fill-opacity="0.22" stroke="#d57f7f" stroke-opacity="0.78" stroke-width="0.9"/>
  <rect x="163.8" y="58.4" width="7.5" height="18.5" fill="#d57f7f" fill-opacity="0.28" stroke="#d57f7f" stroke-opacity="0.85" stroke-width="0.9"/>
  <rect x="157.5" y="38.4" width="11.8" height="9.0" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="1"/>
  <rect x="164.5" y="22.4" width="9.3" height="2.8" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>
  <rect x="144.2" y="40.2" width="6.7" height="3.3" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.4" stroke-width="0.8"/>
  <rect x="109.7" y="40.1" width="5.7" height="5.7" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.6" stroke-width="0.8"/>
  <rect x="107.3" y="60.8" width="14.6" height="4.4" fill="#cf9f56" fill-opacity="0.26" stroke="#cf9f56" stroke-opacity="0.78" stroke-width="0.8"/>
  <rect x="121.4" y="54.4" width="17.2" height="17.2" fill="#cf9f56" fill-opacity="0.20" stroke="#cf9f56" stroke-width="1.2"/>
  <rect x="124.2" y="57.2" width="11.6" height="11.6" fill="#1c1814" fill-opacity="0.65" stroke="#f2ece1" stroke-opacity="0.78" stroke-width="0.9"/>
  <line x1="124.2" y1="57.2" x2="135.8" y2="68.8" stroke="#cf9f56" stroke-opacity="0.35" stroke-width="0.7"/>
  <line x1="135.8" y1="57.2" x2="124.2" y2="68.8" stroke="#cf9f56" stroke-opacity="0.35" stroke-width="0.7"/>
  <circle cx="130" cy="63" r="1.7" fill="#cf9f56"/>
  <line x1="128.4" y1="72.4" x2="131.6" y2="72.4" stroke="#66ad7b" stroke-width="1.4"/>
  <line x1="139.4" y1="65.5" x2="139.4" y2="68.7" stroke="#66ad7b" stroke-width="1.4"/>
  <g transform="translate(226 26)">
    <polygon points="0,-10 3.8,-2.5 0,-4.4 -3.8,-2.5" fill="#cf9f56"/>
    <text x="0" y="9" text-anchor="middle" fill="#cf9f56" font-family="JetBrains Mono, monospace" font-size="9" font-weight="700" letter-spacing="0.06em">N</text>
  </g>
  <g transform="translate(18 106)">
    <line x1="0" y1="0" x2="26" y2="0" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="0" y1="-2.5" x2="0" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="26" y1="-2.5" x2="26" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <text x="13" y="-4" text-anchor="middle" fill="#f2ece1" fill-opacity="0.52" font-family="JetBrains Mono, monospace" font-size="7" letter-spacing="0.08em">10M</text>
  </g>
</svg>"""

# Map 1: Concourse Airport Terminal & Tarmac Blueprint
const _SVG_CONCOURSE_BLUEPRINT = """<svg class="map-blueprint-svg" viewBox="0 0 260 124" fill="none" role="img" aria-label="Concourse airport terminal overhead blueprint">
  <defs>
    <pattern id="cc-grid" width="12" height="12" patternUnits="userSpaceOnUse">
      <path d="M 12 0 L 0 0 0 12" stroke="#dbe6f2" stroke-opacity="0.06" stroke-width="0.7"/>
    </pattern>
  </defs>
  <rect width="260" height="124" fill="#14181d"/>
  <rect width="260" height="124" fill="url(#cc-grid)"/>
  <path d="M12 16V10H18M248 16V10H242M12 108V114H18M248 108V114H242" stroke="#cf9f56" stroke-opacity="0.42" stroke-width="1"/>
  <rect x="72" y="11" width="116" height="104" fill="#1d242c" fill-opacity="0.78" stroke="#f2ece1" stroke-opacity="0.56" stroke-width="1.4"/>
  <!-- West Airport Concourse Terminal Hall & Security Counters -->
  <rect x="76" y="16" width="38" height="94" fill="#2c3540" fill-opacity="0.86" stroke="#9a8fcf" stroke-opacity="0.82" stroke-width="1.1"/>
  <line x1="114" y1="16" x2="114" y2="110" stroke="#7b91cf" stroke-width="1.6" stroke-dasharray="4 2"/>
  <rect x="82" y="24" width="12" height="22" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.55" stroke-width="0.8"/>
  <rect x="82" y="54" width="12" height="18" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.72" stroke-width="0.8"/>
  <rect x="82" y="80" width="12" height="20" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.55" stroke-width="0.8"/>
  <rect x="100" y="34" width="8" height="14" fill="#cf9f56" fill-opacity="0.22" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>
  <rect x="100" y="72" width="8" height="14" fill="#cf9f56" fill-opacity="0.22" stroke="#cf9f56" stroke-opacity="0.75" stroke-width="0.8"/>
  <!-- Elevated Jetway Boarding Bridge -->
  <polygon points="114,55 144,45 147,52 114,63" fill="#cf9f56" fill-opacity="0.28" stroke="#cf9f56" stroke-width="1.1"/>
  <!-- Tarmac Centerline & Apron Markings -->
  <line x1="126" y1="18" x2="126" y2="108" stroke="#cf9f56" stroke-opacity="0.26" stroke-width="0.8" stroke-dasharray="3 3"/>
  <!-- Wide-Body Parked Airliner on East Tarmac -->
  <path d="M161,20 C166,20 168,26 168,36 L168,94 L164,106 L158,106 L154,94 L154,36 C154,26 156,20 161,20 Z" fill="#3a4552" stroke="#f2ece1" stroke-opacity="0.85" stroke-width="1.1"/>
  <polygon points="154,50 130,66 132,72 154,64" fill="#3a4552" fill-opacity="0.78" stroke="#f2ece1" stroke-opacity="0.72" stroke-width="0.9"/>
  <polygon points="168,50 185,63 185,70 168,64" fill="#3a4552" fill-opacity="0.78" stroke="#f2ece1" stroke-opacity="0.72" stroke-width="0.9"/>
  <polygon points="156,92 144,102 145,105 158,101" fill="#3a4552" stroke="#f2ece1" stroke-opacity="0.6" stroke-width="0.8"/>
  <polygon points="166,92 178,102 177,105 164,101" fill="#3a4552" stroke="#f2ece1" stroke-opacity="0.6" stroke-width="0.8"/>
  <!-- Baggage Carts & Fuel Truck -->
  <rect x="122" y="84" width="14" height="6" rx="1" fill="#d57f7f" fill-opacity="0.24" stroke="#d57f7f" stroke-opacity="0.78" stroke-width="0.8"/>
  <rect x="124" y="22" width="16" height="5" rx="1" fill="#66ad7b" fill-opacity="0.22" stroke="#66ad7b" stroke-opacity="0.72" stroke-width="0.8"/>
  <g transform="translate(226 26)">
    <polygon points="0,-10 3.8,-2.5 0,-4.4 -3.8,-2.5" fill="#cf9f56"/>
    <text x="0" y="9" text-anchor="middle" fill="#cf9f56" font-family="JetBrains Mono, monospace" font-size="9" font-weight="700" letter-spacing="0.06em">N</text>
  </g>
  <g transform="translate(18 106)">
    <line x1="0" y1="0" x2="26" y2="0" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="0" y1="-2.5" x2="0" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="26" y1="-2.5" x2="26" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <text x="13" y="-4" text-anchor="middle" fill="#f2ece1" fill-opacity="0.52" font-family="JetBrains Mono, monospace" font-size="7" letter-spacing="0.08em">10M</text>
  </g>
</svg>"""

# Map 2: Boneyard Twin Hangars + Broken Fuselage Blueprint
const _SVG_BONEYARD_BLUEPRINT = """<svg class="map-blueprint-svg" viewBox="0 0 260 124" fill="none" role="img" aria-label="Boneyard twin hangars overhead blueprint">
  <defs>
    <pattern id="by-grid" width="12" height="12" patternUnits="userSpaceOnUse">
      <path d="M 12 0 L 0 0 0 12" stroke="#f2ece1" stroke-opacity="0.06" stroke-width="0.7"/>
    </pattern>
  </defs>
  <rect width="260" height="124" fill="#18130e"/>
  <rect width="260" height="124" fill="url(#by-grid)"/>
  <path d="M12 16V10H18M248 16V10H242M12 108V114H18M248 108V114H242" stroke="#cf9f56" stroke-opacity="0.40" stroke-width="1"/>
  <rect x="74" y="11" width="112" height="104" fill="#251d15" fill-opacity="0.76" stroke="#f2ece1" stroke-opacity="0.58" stroke-width="1.4"/>
  <!-- North Hangar Bay -->
  <rect x="84" y="16" width="54" height="24" fill="#3a3025" stroke="#cf9f56" stroke-opacity="0.86" stroke-width="1.1"/>
  <line x1="94" y1="16" x2="94" y2="40" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="106" y1="16" x2="106" y2="40" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="118" y1="16" x2="118" y2="40" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="130" y1="16" x2="130" y2="40" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <!-- South Hangar Bay -->
  <rect x="122" y="86" width="54" height="24" fill="#3a3025" stroke="#cf9f56" stroke-opacity="0.86" stroke-width="1.1"/>
  <line x1="132" y1="86" x2="132" y2="110" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="144" y1="86" x2="144" y2="110" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="156" y1="86" x2="156" y2="110" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <line x1="168" y1="86" x2="168" y2="110" stroke="#cf9f56" stroke-opacity="0.28" stroke-width="0.7"/>
  <!-- Central Broken Fuselage (Forward Walk-Through + Aft Tail Wreckage) -->
  <g transform="rotate(-11 130 63)">
    <rect x="88" y="55" width="38" height="15" rx="5" fill="#d57f7f" fill-opacity="0.18" stroke="#f2ece1" stroke-opacity="0.86" stroke-width="1.1" stroke-dasharray="3 1.5"/>
    <line x1="92" y1="62.5" x2="124" y2="62.5" stroke="#cf9f56" stroke-opacity="0.45" stroke-width="0.8" stroke-dasharray="2 2"/>
    <rect x="134" y="56" width="38" height="14" rx="4" fill="#d57f7f" fill-opacity="0.22" stroke="#d57f7f" stroke-opacity="0.88" stroke-width="1.1"/>
    <polygon points="104,70 116,84 123,82 114,70" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="0.8"/>
    <polygon points="146,56 158,42 165,44 155,56" fill="#463c30" stroke="#f2ece1" stroke-opacity="0.65" stroke-width="0.8"/>
  </g>
  <!-- Scrap Stacks & Blast Barriers -->
  <rect x="152" y="20" width="22" height="10" fill="#66ad7b" fill-opacity="0.20" stroke="#66ad7b" stroke-opacity="0.72" stroke-width="0.9"/>
  <rect x="84" y="92" width="22" height="10" fill="#7b91cf" fill-opacity="0.22" stroke="#9a8fcf" stroke-opacity="0.78" stroke-width="0.9"/>
  <rect x="82" y="48" width="6" height="14" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>
  <rect x="174" y="64" width="6" height="14" fill="#3a3228" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="0.8"/>
  <g transform="translate(226 26)">
    <polygon points="0,-10 3.8,-2.5 0,-4.4 -3.8,-2.5" fill="#cf9f56"/>
    <text x="0" y="9" text-anchor="middle" fill="#cf9f56" font-family="JetBrains Mono, monospace" font-size="9" font-weight="700" letter-spacing="0.06em">N</text>
  </g>
  <g transform="translate(18 106)">
    <line x1="0" y1="0" x2="26" y2="0" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="0" y1="-2.5" x2="0" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <line x1="26" y1="-2.5" x2="26" y2="2.5" stroke="#f2ece1" stroke-opacity="0.45" stroke-width="1"/>
    <text x="13" y="-4" text-anchor="middle" fill="#f2ece1" fill-opacity="0.52" font-family="JetBrains Mono, monospace" font-size="7" letter-spacing="0.08em">10M</text>
  </g>
</svg>"""

# All UI copy tables live strictly in Julia (injected via data-snap-copy; ZERO copy tables in JS!)
const _SNAP_COPY_JSON = """{"screens":["TITLE","MAIN","LOBBY","CLASS","OPTIONS","CHOOSE_CLASS","PLAYING","VICTORY"],"maps":["OIL YARD","CONCOURSE","BONEYARD"],"mapFiles":["oilyard","concourse","boneyard"],"modes":["FREE-FOR-ALL","TEAM DEATHMATCH","DOMINATION","1V1 DUEL"],"optKeys":["sens","layout","invert","vib","vol","perf"],"sens":["","1 (Low)","2 (Medium)","3","4 (High)","5","6","7","8 (Very High)","9","10 (Insane)"],"layouts":["DEFAULT","TACTICAL"],"enDis":["DISABLED","ENABLED"],"onOff":["OFF","ON"],"stances":["STAND","CROUCH","PRONE"],"status":["LOSING","TIED","WINNING"],"kfWeap":["M4A1","INT.408","UMP-45","DEAGLE","KNIFE","FRAG","STRIKE","HARRIER","FALL"],"medals":["","FIRST BLOOD","HEADSHOT","DOUBLE KILL","MULTI KILL","QUICKSCOPE","","","","","","UAV READY","AIRSTRIKE READY","HARRIER READY"],"weapons":[{"short":"M4A1 CARBINE","full":"M4A1 CARBINE","cls":"ASSAULT RIFLE","desc":"Balanced automatic carbine with clean irons and crisp mid-range control."},{"short":"INTERCEPTOR","full":"INTERCEPTOR .408","cls":"SNIPER RIFLE","desc":"Bolt-action precision rifle with high-velocity stopping power and clear optics."},{"short":"UMP-45","full":"UMP-45 COMPACT","cls":"SUBMACHINE GUN","desc":"Compact heavy-caliber submachine gun built for fast flanks and tight corners."},{"short":"DESERT EAGLE","full":"DESERT EAGLE .50 AE","cls":"HANDGUN","desc":"Heavy-caliber semi-automatic sidearm with rapid draw speed and crisp close-range punch."}],"perks":[[["SLEIGHT OF HAND PRO","Faster reloading and quicker aim down sights."],["MARATHON","Unlimited sprint stamina across the arena."]],[["STOPPING POWER","Increased bullet damage across every weapon."],["LIGHTWEIGHT","Faster movement speed and agile traversal."]],[["STEADY AIM","Tighter hip-fire accuracy on the move."],["NINJA","Quiet footsteps for stealth flanks."]]],"roster":[{"tag":"TF141","name":"OPERATOR","rank":70,"title":"JOINED THE CLUB","motto":"SQUAD LEADER","self":true},{"tag":"TF141","name":"GHOST-01","rank":70,"title":"DEAD SILENCE","motto":"OVERWATCH"},{"tag":"RGR","name":"VIPER-02","rank":64,"title":"HEADHUNTER","motto":"FLANKER"},{"tag":"SOG","name":"APEX-03","rank":70,"title":"THE DESTROYER","motto":"POINTMAN"},{"tag":"TF141","name":"RECON-04","rank":52,"title":"SILENT STRIKE","motto":"MID-TOWER"},{"tag":"RGR","name":"TITAN-05","rank":70,"title":"UNSTOPPABLE","motto":"HEAVY ASSAULT"},{"tag":"SOG","name":"ECHO-06","rank":45,"title":"HIGH COMMAND","motto":"SUPPORT"}],"classes":[{"title":"CUSTOM CLASS 1","role":"CUSTOM LOADOUT","w":-1,"p1":-1,"p2":-1,"p3":-1},{"title":"FIRST RECON","role":"ASSAULT","w":0,"p1":0,"p2":0,"p3":0},{"title":"OVERWATCH","role":"RECON SNIPER","w":1,"p1":0,"p2":0,"p3":0},{"title":"BREACHER","role":"CLOSE QUARTERS","w":2,"p1":1,"p2":1,"p3":1}]}"""

const _SNAP_ROSTER_SSR = [
    ("TF141", "OPERATOR", 70, true),
    ("TF141", "GHOST-01", 70, false),
    ("RGR",   "VIPER-02", 64, false),
    ("SOG",   "APEX-03",  70, false),
    ("TF141", "RECON-04", 52, false),
    ("RGR",   "TITAN-05", 70, false),
    ("SOG",   "ECHO-06",  45, false),
]

function _snap_brand_lockup(; large::Bool=false)
    Div(
        :class => large ? "snap-brand-lockup is-large" : "snap-brand-lockup",
        RawHtml("""<svg class="snap-svg-mark" viewBox="0 0 100 100" fill="none" aria-hidden="true"><g transform="translate(-3 0)"><rect x="18" y="15" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="28" y="25" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="38" y="35" width="50" height="50" rx="9" fill="#9a8fcf" stroke="#1c1814" stroke-width="5"/><circle cx="63" cy="60" r="9" fill="#FBF8F1"/></g></svg>"""),
        RawHtml("""<span class="snap-wordmark" aria-label="play.snapshot"><span class="wm-play">play<span class="wm-dot">.</span></span><span class="wm-snap">snap</span><span class="wm-shot">sh<svg class="wm-reticle" viewBox="0 0 28 28" fill="none" aria-hidden="true"><circle cx="14" cy="14" r="7.5" stroke="currentColor" stroke-width="3.0"/><line x1="14" y1="2.2" x2="14" y2="6.6" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="14" y1="21.4" x2="14" y2="25.8" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="2.2" y1="14" x2="6.6" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="21.4" y1="14" x2="25.8" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><circle cx="14" cy="14" r="2.0" fill="#cf9f56"/></svg>t</span></span>"""),
    )
end

function _mw2_item(action::String, label::String; active::Bool=false, badge::String="A", on_click=nothing)
    if on_click === nothing
        return Button(
            :type => "button",
            :class => active ? "mw2-item is-active" : "mw2-item",
            Symbol("data-act") => action,
            Span(:class => "mi-txt", label),
            Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
            Span(:class => "mi-badge", badge),
        )
    end
    return Button(
        :type => "button",
        :class => active ? "mw2-item is-active" : "mw2-item",
        Symbol("data-act") => action,
        :on_click => on_click,
        Span(:class => "mi-txt", label),
        Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
        Span(:class => "mi-badge", badge),
    )
end

function _opt_row(opt_key::String, label::String, val_attr::String, default_val::String, desc::String; active::Bool=false, on_prev=nothing, on_next=nothing)
    prev_btn = on_prev === nothing ?
        Button(:type => "button", :class => "opt-step opt-prev", Symbol("data-opt-step") => "prev", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Previous " * label, "‹") :
        Button(:type => "button", :class => "opt-step opt-prev", Symbol("data-opt-step") => "prev", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Previous " * label, :on_click => on_prev, "‹")
    next_btn = on_next === nothing ?
        Button(:type => "button", :class => "opt-step opt-next", Symbol("data-opt-step") => "next", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Next " * label, "›") :
        Button(:type => "button", :class => "opt-step opt-next", Symbol("data-opt-step") => "next", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Next " * label, :on_click => on_next, "›")
    Div(
        :class => active ? "opt-row is-active" : "opt-row",
        :role => "button",
        :tabindex => "0",
        Symbol("data-opt") => opt_key,
        Symbol("data-opt-title") => label,
        Symbol("data-opt-desc") => desc,
        Span(:class => "opt-k", label),
        Span(
            :class => "opt-ctrl",
            prev_btn,
            Span(:class => "opt-v", Symbol(val_attr) => "1", default_val),
            next_btn,
        ),
    )
end

function _cac_stat_row(label::String, stat_attr::String, bonus_attr::String, base_w::String, bonus_w::String)
    Div(
        :class => "stat-row",
        Span(:class => "stat-lbl", label),
        Div(
            :class => "stat-track",
            Div(:class => "stat-fill", :style => "width:" * base_w, Symbol(stat_attr) => "1"),
            Div(:class => "stat-bonus", :style => "width:" * bonus_w, Symbol(bonus_attr) => "1"),
        ),
    )
end

function _pr_rule_row(lbl::String, key::String, val_attr::String, default_val::String; on_prev=nothing, on_next=nothing)
    pbtn = on_prev === nothing ?
        Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "prev", Symbol("data-pr-key") => key, "‹") :
        Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "prev", Symbol("data-pr-key") => key, :on_click => on_prev, "‹")
    nbtn = on_next === nothing ?
        Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "next", Symbol("data-pr-key") => key, "›") :
        Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "next", Symbol("data-pr-key") => key, :on_click => on_next, "›")
    Div(
        :class => "pr-row",
        Span(:class => "pr-lbl", lbl),
        Span(:class => "pr-ctrl", pbtn, Span(:class => "pr-val", Symbol(val_attr) => "1", default_val), nbtn),
    )
end

function _roster_row(idx::Int, tag::String, name::String, rk::String, on_click; is_self::Bool=false)
    cls = is_self ? "roster-row is-self is-selected" : "roster-row"
    Div(
        :class => cls,
        Symbol("data-roster-idx") => string(idx),
        :on_click => on_click,
        Span(:class => "rr-tag", "[" * tag * "]"),
        Span(:class => "rr-name", name),
        Span(:class => "rr-rank", rk),
    )
end

function _pi_bind(desc::String, keycap::String)
    Div(:class => "pi-bind-row", Span(:class => "pi-bind-desc", desc), Span(:class => "pi-bind-key", keycap))
end

@island function PlayArena()
    # Genuine Therapy.jl reactive WasmGC signals (19 Int32 signals matching SnapUIState defaults 1:1)
    screen, set_screen                   = create_signal(Int32(0))
    paused, set_paused                   = create_signal(Int32(0))
    weapon, set_weapon                   = create_signal(Int32(0))
    perk1, set_perk1                     = create_signal(Int32(0))
    perk2, set_perk2                     = create_signal(Int32(0))
    perk3, set_perk3                     = create_signal(Int32(0))
    map_id, set_map_id                   = create_signal(Int32(0))
    mode_id, set_mode_id                 = create_signal(Int32(0))
    is_private, set_is_private           = create_signal(Int32(0))
    sens, set_sens                       = create_signal(Int32(2))
    layout, set_layout                   = create_signal(Int32(0))
    invert_y, set_invert_y               = create_signal(Int32(0))
    vib, set_vib                         = create_signal(Int32(1))
    vol, set_vol                         = create_signal(Int32(8))
    perf_ov, set_perf_ov                 = create_signal(Int32(0))
    focused_opt, set_focused_opt         = create_signal(Int32(0))
    selected_roster, set_selected_roster = create_signal(Int32(0))
    hover_class, set_hover_class         = create_signal(Int32(0))
    room_code_flag, set_room_code_flag   = create_signal(Int32(0))

    create_effect(() -> begin
        _ = screen() + paused() + weapon() + perk1() + perk2() + perk3() +
            map_id() + mode_id() + is_private() + sens() + layout() +
            invert_y() + vib() + vol() + perf_ov() + focused_opt() +
            selected_roster() + hover_class() + room_code_flag()
        nothing
    end)

    Div(
        :class => "snap-stage",
        Symbol("data-snap-arena") => "1",
        Symbol("data-snap-build") => "r2-pure-julia-v3",
        Symbol("data-snap-copy") => _SNAP_COPY_JSON,

        # Full-viewport WebGPU 4x MSAA HDR 3D Arena Canvas
        Canvas(
            :class => "snap-canvas",
            Symbol("data-snap-canvas") => "1",
        ),

        # Warm charcoal menu backdrop over live sunlit arena flythrough
        Div(:class => "mw2-backdrop", Symbol("data-mw2-backdrop") => "1"),

        # Opt-in Perf Overlay (hidden unless body.show-perf-overlay AND live gameplay)
        Div(
            :class => "mw2-version-bar snap-perf-pill",
            Span(:class => "ver-perf", Symbol("data-snap-perf") => "1", "120 FPS"),
            Span(:class => "sr-only", Symbol("data-snap-backend") => "1", "WebGPU 4x MSAA HDR • WasmGC"),
        ),

        # =====================================================================
        # SCREEN 0: TITLE SCREEN (PRESS START)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-title-screen",
            Symbol("data-screen") => "TITLE",
            Symbol("data-act") => "enter-main",
            :on_click => () -> set_screen(Int32(1)),
            Div(
                :class => "title-center",
                _snap_brand_lockup(; large=true),
                Div(:class => "press-start", "PRESS START  /  CLICK TO ENTER"),
            ),
            Div(:class => "mw2-esrb", "play.snapshot.show"),
        ),

        # =====================================================================
        # SCREEN 1: MULTIPLAYER MAIN MENU
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-main-screen is-hidden",
            Symbol("data-screen") => "MAIN",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-menu-spacer"),
                Div(:class => "mw2-col-header mw2-main-header", "MULTIPLAYER"),
                Div(
                    :class => "mw2-menu-list",
                    _mw2_item("play-online", "PLAY ONLINE"; active=true,
                        on_click = () -> begin set_is_private(Int32(0)); set_screen(Int32(2)) end),
                    _mw2_item("private-match", "PRIVATE MATCH";
                        on_click = () -> begin set_is_private(Int32(1)); set_screen(Int32(2)) end),
                    _mw2_item("main-cac", "CREATE A CLASS";
                        on_click = () -> set_screen(Int32(3))),
                    Div(:class => "mw2-hr"),
                    _mw2_item("main-options", "OPTIONS";
                        on_click = () -> set_screen(Int32(4))),
                    _mw2_item("back-title", "TITLE SCREEN";
                        on_click = () -> set_screen(Int32(0))),
                ),
                Div(:class => "mw2-esrb-left", "play.snapshot.show"),
            ),
            Div(
                :class => "mw2-main-right",
                _snap_brand_lockup(),
            ),
        ),

        # =====================================================================
        # SCREEN 2: PRE-GAME MULTIPLAYER LOBBY (PUBLIC & PRIVATE ROOMS)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-lobby-screen is-hidden",
            Symbol("data-screen") => "LOBBY",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", Symbol("data-lobby-title") => "1", "FREE-FOR-ALL"),
                Div(:class => "mw2-lobby-status", Symbol("data-lobby-countdown") => "1", "MATCH STARTING IN 0:10"),
                Div(
                    :class => "mw2-menu-list is-compact",
                    _mw2_item("lobby-start", "START MATCH"; active=true,
                        on_click = () -> set_screen(Int32(5))),
                    _mw2_item("lobby-cac", "CREATE A CLASS";
                        on_click = () -> set_screen(Int32(3))),
                    _mw2_item("lobby-vote", "VOTE TO SKIP";
                        on_click = () -> set_map_id((map_id() + Int32(1)) % Int32(3))),
                    Div(:class => "mw2-hr"),
                    _mw2_item("lobby-options", "OPTIONS";
                        on_click = () -> set_screen(Int32(4))),
                    _mw2_item("lobby-leave", "LEAVE LOBBY";
                        on_click = () -> set_screen(Int32(1))),
                ),
                Div(
                    :class => "mw2-map-card",
                    Div(
                        :class => "map-thumb",
                        Div(Symbol("data-map-bp") => "0", RawHtml(_SVG_OILYARD_BLUEPRINT)),
                        Div(:class => "is-hidden", Symbol("data-map-bp") => "1", RawHtml(_SVG_CONCOURSE_BLUEPRINT)),
                        Div(:class => "is-hidden", Symbol("data-map-bp") => "2", RawHtml(_SVG_BONEYARD_BLUEPRINT)),
                    ),
                    Div(
                        :class => "map-caption",
                        Span(:class => "map-name", Symbol("data-lobby-map-name") => "1", "OIL YARD"),
                        Span(:class => "map-mode", Symbol("data-lobby-mode-name") => "1", "FREE-FOR-ALL"),
                    ),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(
                        :type => "button", :class => "mw2-back-btn", Symbol("data-act") => "lobby-leave",
                        :on_click => () -> set_screen(Int32(1)),
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
            Div(
                :class => "mw2-lobby-right",
                # Room Invite Code Pill (shows active room code + COPY LINK for ?room=XXXX)
                Div(
                    :class => "mw2-room-pill",
                    Symbol("data-room-pill") => "1",
                    Span(:class => "room-pill-lbl", "ROOM"),
                    Span(:class => "room-pill-code", Symbol("data-room-code") => "1", "PUBLIC"),
                    Button(
                        :type => "button",
                        :class => "room-pill-btn",
                        Symbol("data-act") => "copy-room-link",
                        :on_click => () -> set_room_code_flag(Int32(1)),
                        "COPY LINK",
                    ),
                ),
                Div(
                    :class => "roster-header",
                    Span(Symbol("data-roster-count") => "1", "7 PLAYERS (8 MAX)"),
                    Span(:class => "rh-sub", Symbol("data-roster-sub") => "1", "1 player in party"),
                ),
                Div(
                    :class => "roster-list",
                    Symbol("data-lobby-roster") => "1",
                    _roster_row(0, "TF141", "OPERATOR", "70", () -> set_selected_roster(Int32(0)); is_self=true),
                    _roster_row(1, "TF141", "GHOST-01", "70", () -> set_selected_roster(Int32(1))),
                    _roster_row(2, "RGR",   "VIPER-02", "64", () -> set_selected_roster(Int32(2))),
                    _roster_row(3, "SOG",   "APEX-03",  "70", () -> set_selected_roster(Int32(3))),
                    _roster_row(4, "TF141", "RECON-04", "52", () -> set_selected_roster(Int32(4))),
                    _roster_row(5, "RGR",   "TITAN-05", "70", () -> set_selected_roster(Int32(5))),
                    _roster_row(6, "SOG",   "ECHO-06",  "45", () -> set_selected_roster(Int32(6))),
                ),
                # Private Match Host Rules Panel (visible when is_private == 1)
                Div(
                    :class => "mw2-private-rules is-hidden",
                    Symbol("data-private-rules") => "1",
                    Div(
                        :class => "pr-header",
                        Span(:class => "pr-eyebrow", "MATCH RULES"),
                        Span(:class => "pr-badge", "HOST CONTROLS"),
                    ),
                    Div(
                        :class => "pr-grid",
                        _pr_rule_row("MAP", "map", "data-pr-map", "OIL YARD";
                            on_prev = () -> set_map_id((map_id() + Int32(2)) % Int32(3)),
                            on_next = () -> set_map_id((map_id() + Int32(1)) % Int32(3))),
                        _pr_rule_row("MODE", "mode", "data-pr-mode", "FREE-FOR-ALL";
                            on_prev = () -> set_mode_id((mode_id() + Int32(3)) % Int32(4)),
                            on_next = () -> set_mode_id((mode_id() + Int32(1)) % Int32(4))),
                        _pr_rule_row("SCORE LIMIT", "limit", "data-pr-limit", "30"),
                        _pr_rule_row("BOTS", "bots", "data-pr-bots", "6"),
                    ),
                ),
                # Calling Card (matches initial SnapUIState & ROSTER[0] 1:1 -> zero SSR hydration flash)
                Div(
                    :class => "calling-card",
                    Div(:class => "cc-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
                    Div(
                        :class => "cc-body",
                        Div(:class => "cc-title", Symbol("data-cc-title") => "1", "JOINED THE CLUB"),
                        Div(:class => "cc-meta",
                            Span(:class => "cc-tag", Symbol("data-cc-tag") => "1", "[TF141] OPERATOR"),
                            Span(:class => "cc-rank", Symbol("data-cc-rank") => "1", "LV 70 • SQUAD LEADER"),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 3: CREATE A CLASS (TABS + FROSTED BAND + SECONDARY + EQUIP + PERKS)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-cac-screen is-hidden",
            Symbol("data-screen") => "CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CREATE A CLASS"),
                Div(:class => "mw2-sub-bar", "PRIMARY WEAPON"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-weapon") => "0",
                        :on_click => () -> set_weapon(Int32(0)), Span("M4A1 CARBINE")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "1",
                        :on_click => () -> set_weapon(Int32(1)), Span("INTERCEPTOR .408")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-weapon") => "2",
                        :on_click => () -> set_weapon(Int32(2)), Span("UMP-45")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 1"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p1") => "0",
                        :on_click => () -> set_perk1(Int32(0)), Span("SLEIGHT OF HAND PRO")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p1") => "1",
                        :on_click => () -> set_perk1(Int32(1)), Span("MARATHON")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 2"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p2") => "0",
                        :on_click => () -> set_perk2(Int32(0)), Span("STOPPING POWER")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p2") => "1",
                        :on_click => () -> set_perk2(Int32(1)), Span("LIGHTWEIGHT")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 3"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => "cac-choice is-active", Symbol("data-cac-p3") => "0",
                        :on_click => () -> set_perk3(Int32(0)), Span("STEADY AIM")),
                    Button(:type => "button", :class => "cac-choice", Symbol("data-cac-p3") => "1",
                        :on_click => () -> set_perk3(Int32(1)), Span("NINJA")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(
                        :type => "button", :class => "mw2-back-btn", Symbol("data-act") => "cac-back",
                        :on_click => () -> set_screen(Int32(2)),
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),

            Div(
                :class => "mw2-cac-right",
                Div(
                    :class => "cac-slot-tabs",
                    Button(:type => "button", :class => "cac-slot-tab is-active", Symbol("data-cac-preset") => "0",
                        :on_click => () -> set_weapon(Int32(0)), "CUSTOM 1"),
                    Button(:type => "button", :class => "cac-slot-tab", Symbol("data-cac-preset") => "1",
                        :on_click => () -> set_weapon(Int32(1)), "SNIPER"),
                    Button(:type => "button", :class => "cac-slot-tab", Symbol("data-cac-preset") => "2",
                        :on_click => () -> set_weapon(Int32(2)), "BREACHER"),
                ),
                Div(
                    :class => "mw2-frosted-band",
                    Div(
                        :class => "band-left",
                        Div(:class => "band-wname", Symbol("data-cac-weap-name") => "1", "M4A1 CARBINE"),
                        Div(:class => "band-wcls", Symbol("data-cac-weap-cls") => "1", "ASSAULT RIFLE"),
                        P(:class => "band-wdesc", Symbol("data-cac-weap-desc") => "1", "Balanced automatic carbine with clean irons and crisp mid-range control."),
                    ),
                    Div(
                        :class => "band-stats",
                        _cac_stat_row("DAMAGE", "data-stat-dmg", "data-stat-dmg-bonus", "52%", "18%"),
                        _cac_stat_row("RANGE", "data-stat-rng", "data-stat-rng-bonus", "74%", "0%"),
                        _cac_stat_row("ACCURACY", "data-stat-acc", "data-stat-acc-bonus", "78%", "8%"),
                        _cac_stat_row("MOBILITY", "data-stat-mob", "data-stat-mob-bonus", "76%", "0%"),
                        _cac_stat_row("FIRE RATE", "data-stat-rof", "data-stat-rof-bonus", "82%", "6%"),
                    ),
                    Div(
                        :class => "cac-loadout-meta",
                        Div(
                            :class => "cac-secondary-badge",
                            Span(:class => "cac-slot-eyebrow", "SECONDARY [Q / 4]"),
                            Div(
                                :class => "cac-secondary-row",
                                Span(:class => "cac-secondary-name", "DESERT EAGLE .50 AE"),
                                Span(:class => "cac-secondary-cls", "HANDGUN"),
                            ),
                        ),
                        Div(
                            :class => "cac-equip-strip",
                            Div(
                                :class => "cac-equip-item",
                                Span(:class => "cac-equip-ico", RawHtml(_SVG_FRAG_ICO)),
                                Div(
                                    :class => "cac-equip-copy",
                                    Span(:class => "cac-equip-lbl", "LETHAL"),
                                    Span(:class => "cac-equip-name", "FRAG GRENADE [G]"),
                                ),
                            ),
                            Div(
                                :class => "cac-equip-item is-tactical",
                                Span(:class => "cac-equip-ico", RawHtml(_SVG_STUN_ICO)),
                                Div(
                                    :class => "cac-equip-copy",
                                    Span(:class => "cac-equip-lbl", "TACTICAL"),
                                    Span(:class => "cac-equip-name", "STUN GRENADE [E]"),
                                ),
                            ),
                        ),
                    ),
                    Div(
                        :class => "cac-perk-strip",
                        Div(
                            :class => "perk-slot p1",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_1)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 1"),
                                Div(:class => "pk-name", Symbol("data-cac-p1-name") => "1", "SLEIGHT OF HAND PRO"),
                                Div(:class => "pk-desc", Symbol("data-cac-p1-desc") => "1", "Faster reloading and quicker aim down sights."),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p2",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_2)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 2"),
                                Div(:class => "pk-name", Symbol("data-cac-p2-name") => "1", "STOPPING POWER"),
                                Div(:class => "pk-desc", Symbol("data-cac-p2-desc") => "1", "Increased bullet damage across every weapon."),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p3",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_3)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-slot-lbl", "PERK 3"),
                                Div(:class => "pk-name", Symbol("data-cac-p3-name") => "1", "STEADY AIM"),
                                Div(:class => "pk-desc", Symbol("data-cac-p3-desc") => "1", "Tighter hip-fire accuracy on the move."),
                            ),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 4: OPTIONS (ALL 6 OPTIONS INCLUDING PERFORMANCE OVERLAY)
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-opt-screen is-hidden",
            Symbol("data-screen") => "OPTIONS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "OPTIONS"),
                Div(
                    :class => "opt-list",
                    _opt_row("sens", "LOOK SENSITIVITY", "data-opt-sens-val", "2 (Medium)",
                        "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters.";
                        active=true,
                        on_prev = () -> begin set_focused_opt(Int32(0)); set_sens(sens() > Int32(1) ? sens() - Int32(1) : Int32(1)) end,
                        on_next = () -> begin set_focused_opt(Int32(0)); set_sens(sens() < Int32(10) ? sens() + Int32(1) : Int32(10)) end),
                    _opt_row("layout", "BUTTON LAYOUT", "data-opt-layout-val", "DEFAULT",
                        "Switches crouch and melee bindings between Default and Tactical setups. Tactical maps crouch to V/R3 and melee to C/B.";
                        on_prev = () -> begin set_focused_opt(Int32(1)); set_layout(Int32(1) - layout()) end,
                        on_next = () -> begin set_focused_opt(Int32(1)); set_layout(Int32(1) - layout()) end),
                    _opt_row("invert", "LOOK INVERSION", "data-opt-invert-val", "DISABLED",
                        "Reverses vertical pitch input when aiming up or down. Enable if you prefer flight-style camera controls.";
                        on_prev = () -> begin set_focused_opt(Int32(2)); set_invert_y(Int32(1) - invert_y()) end,
                        on_next = () -> begin set_focused_opt(Int32(2)); set_invert_y(Int32(1) - invert_y()) end),
                    _opt_row("vib", "CONTROLLER VIBRATION", "data-opt-vib-val", "ENABLED",
                        "Toggles tactile gamepad rumble on weapon fire, reloads, and incoming hits.";
                        on_prev = () -> begin set_focused_opt(Int32(3)); set_vib(Int32(1) - vib()) end,
                        on_next = () -> begin set_focused_opt(Int32(3)); set_vib(Int32(1) - vib()) end),
                    _opt_row("vol", "MASTER VOLUME", "data-opt-vol-val", "80%",
                        "Controls master audio volume for gunfire, footsteps, killstreak callouts, and interface feedback.";
                        on_prev = () -> begin set_focused_opt(Int32(4)); set_vol(vol() > Int32(0) ? vol() - Int32(1) : Int32(0)) end,
                        on_next = () -> begin set_focused_opt(Int32(4)); set_vol(vol() < Int32(10) ? vol() + Int32(1) : Int32(10)) end),
                    _opt_row("perf", "PERFORMANCE OVERLAY", "data-opt-perf-val", "OFF",
                        "Displays live frame rate and simulation tick timing during active gameplay.";
                        on_prev = () -> begin set_focused_opt(Int32(5)); set_perf_ov(Int32(1) - perf_ov()) end,
                        on_next = () -> begin set_focused_opt(Int32(5)); set_perf_ov(Int32(1) - perf_ov()) end),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(
                        :type => "button", :class => "mw2-back-btn", Symbol("data-act") => "opt-back",
                        :on_click => () -> set_screen(Int32(2)),
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
            Div(
                :class => "mw2-opt-right",
                Div(
                    :class => "mw2-frosted-band is-compact opt-desc-card",
                    Div(:class => "opt-desc-eyebrow", "SETTING"),
                    Div(:id => "opt-desc-title", :class => "opt-note-title", "LOOK SENSITIVITY"),
                    P(:id => "opt-desc-body", :class => "opt-note-body", "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters."),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 5: IN-MATCH CHOOSE CLASS + LIVE LOADOUT PREVIEW CARD
        # =====================================================================
        Div(
            :class => "mw2-screen mw2-choose-screen is-hidden",
            Symbol("data-screen") => "CHOOSE_CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CHOOSE CLASS"),
                Div(:class => "mw2-sub-bar", Symbol("data-choose-sub") => "1", "OIL YARD • FREE-FOR-ALL"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-spawn-class") => "custom", Symbol("data-hover-cls") => "0",
                        :on_click => () -> begin set_hover_class(Int32(0)); set_screen(Int32(6)) end,
                        Span(:class => "mi-txt", "CUSTOM CLASS 1"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "assault", Symbol("data-hover-cls") => "1",
                        :on_click => () -> begin set_hover_class(Int32(1)); set_weapon(Int32(0)); set_screen(Int32(6)) end,
                        Span(:class => "mi-txt", "FIRST RECON (M4A1)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "sniper", Symbol("data-hover-cls") => "2",
                        :on_click => () -> begin set_hover_class(Int32(2)); set_weapon(Int32(1)); set_screen(Int32(6)) end,
                        Span(:class => "mi-txt", "OVERWATCH (INTERCEPTOR)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "smg", Symbol("data-hover-cls") => "3",
                        :on_click => () -> begin set_hover_class(Int32(3)); set_weapon(Int32(2)); set_screen(Int32(6)) end,
                        Span(:class => "mi-txt", "BREACHER (UMP-45)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    _mw2_item("choose-cac", "EDIT CUSTOM CLASS"; on_click = () -> set_screen(Int32(3))),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "choose-back",
                        :on_click => () -> set_screen(Int32(2)),
                        Span("BACK"), Span(:class => "xbox-b", "B")),
                ),
            ),
            Div(
                :class => "mw2-choose-right",
                Div(
                    :class => "mw2-class-preview",
                    Div(
                        :class => "cp-header",
                        Div(
                            Div(:class => "cp-eyebrow", "DEPLOY LOADOUT"),
                            Div(:class => "cp-title", Symbol("data-cp-title") => "1", "CUSTOM CLASS 1"),
                        ),
                        Span(:class => "cp-role", Symbol("data-cp-role") => "1", "CUSTOM LOADOUT"),
                    ),
                    Div(
                        :class => "cp-weapons",
                        Div(
                            :class => "cp-slot is-primary",
                            Div(:class => "cp-slot-lbl", "PRIMARY"),
                            Div(:class => "cp-slot-val", Symbol("data-cp-primary") => "1", "M4A1 CARBINE"),
                            Div(:class => "cp-slot-sub", Symbol("data-cp-primary-cls") => "1", "ASSAULT RIFLE"),
                        ),
                        Div(
                            :class => "cp-slot",
                            Div(:class => "cp-slot-lbl", "SECONDARY"),
                            Div(:class => "cp-slot-val", "DESERT EAGLE .50 AE"),
                            Div(:class => "cp-slot-sub", "HANDGUN"),
                        ),
                    ),
                    Div(
                        :class => "cp-equip-row",
                        Span(:class => "cp-equip-pill", Span(:class => "cp-equip-tag", "LETHAL"), Span("FRAG GRENADE [G]")),
                        Span(:class => "cp-equip-pill", Span(:class => "cp-equip-tag", "TACTICAL"), Span("STUN GRENADE [E]")),
                    ),
                    Div(
                        :class => "cp-perks",
                        Div(:class => "cp-perk p1", Div(:class => "cp-perk-lbl", "PERK 1"), Div(:class => "cp-perk-name", Symbol("data-cp-p1") => "1", "SLEIGHT OF HAND PRO")),
                        Div(:class => "cp-perk p2", Div(:class => "cp-perk-lbl", "PERK 2"), Div(:class => "cp-perk-name", Symbol("data-cp-p2") => "1", "STOPPING POWER")),
                        Div(:class => "cp-perk p3", Div(:class => "cp-perk-lbl", "PERK 3"), Div(:class => "cp-perk-name", Symbol("data-cp-p3") => "1", "STEADY AIM")),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 6: LIVE GAMEPLAY HUD
        # =====================================================================
        Div(
            :class => "snap-hud is-hidden",
            Symbol("data-snap-hud") => "1",

            # Damage Edge Vignette & Directional Hurt Arc
            Div(:class => "hud-vignette", Symbol("data-snap-vignette") => "1"),
            Div(:class => "hud-hurt-arc", Symbol("data-snap-hurt-arc") => "1", RawHtml(_SVG_HURT_ARC)),

            # Classic 4-Tick Dynamic Crosshair
            Div(
                :class => "hud-crosshair",
                Symbol("data-snap-crosshair") => "1",
                Span(:class => "xh-t"), Span(:class => "xh-b"),
                Span(:class => "xh-l"), Span(:class => "xh-r"),
            ),

            # Tapered Mil-Dot Sniper Scope Overlay + Hold Breath Prompt
            Div(
                :class => "mw2-scope-overlay",
                Symbol("data-snap-scope") => "1",
                Div(
                    :class => "scope-ring",
                    Div(:class => "scope-h"),
                    Div(:class => "scope-v"),
                    Div(:class => "scope-dot"),
                ),
                Div(
                    :class => "scope-breath",
                    Symbol("data-scope-breath") => "1",
                    Span("HOLD"),
                    Span(:class => "breath-key", "SHIFT"),
                    Span("TO STEADY"),
                ),
            ),

            # Iconic X Hitmarker
            Div(
                :class => "hud-hitmarker",
                Symbol("data-snap-hitmarker") => "1",
                Span(:class => "hm-1"), Span(:class => "hm-2"),
                Span(:class => "hm-3"), Span(:class => "hm-4"),
            ),

            # Score Popup, Medal Banner, Respawn Notice
            Div(:class => "hud-medal", Symbol("data-snap-medal") => "1", "FIRST BLOOD"),
            Div(:class => "hud-popup", Symbol("data-snap-popup") => "1", "+50"),
            Div(:class => "hud-respawn", Symbol("data-snap-respawn") => "1", "KILLED IN ACTION"),

            # TOP-LEFT: Framed Tactical Minimap
            Div(
                :class => "mw2-radar-wrap",
                Canvas(:class => "mw2-radar", :width => "156", :height => "156", Symbol("data-snap-radar") => "1"),
            ),

            # Domination A/B/C Flag Status Pills (visible in Domination mode)
            Div(
                :class => "mw2-dom-flags is-hidden",
                Symbol("data-dom-flags") => "1",
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "0", "A"),
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "1", "B"),
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "2", "C"),
            ),

            # Final Killcam Cinematic Letterbox Bar
            Div(
                :class => "mw2-killcam-bar",
                Symbol("data-killcam-bar") => "1",
                Div(
                    :class => "kc-top",
                    Span(:class => "kc-title", "FINAL KILLCAM"),
                    Span(:class => "kc-badge", "REPLAY"),
                ),
                Div(
                    :class => "kc-bottom",
                    Div(:class => "kc-footer", Symbol("data-kc-footer") => "1", "OPERATOR [M4A1] GHOST-01"),
                    Span(:class => "kc-skip", "MATCH COMPLETE"),
                ),
            ),

            # BOTTOM-LEFT: Killfeed + Crest/Timer + Slanted Score Bars
            Div(
                :class => "mw2-bl-hud",
                Div(:class => "hud-killfeed", Symbol("data-snap-killfeed") => "1"),
                Div(:class => "mw2-status is-tie", Symbol("data-hud-status") => "1", "TIED"),
                Div(
                    :class => "mw2-score-cluster",
                    Div(
                        :class => "mw2-crest",
                        Span(:class => "crest-ico", RawHtml(_SVG_PRESTIGE_CREST)),
                        Span(:class => "crest-timer", Symbol("data-hud-timer") => "1", "10:00"),
                    ),
                    Div(
                        :class => "mw2-bars",
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev", RawHtml(_SVG_CHEV_RIGHT)),
                            Span(:class => "bar-num", Symbol("data-hud-my-k") => "1", "0"),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-my", Symbol("data-hud-my-bar") => "1")),
                        ),
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev is-empty", " "),
                            Span(:class => "bar-num", Symbol("data-hud-en-k") => "1", "0"),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-en", Symbol("data-hud-en-bar") => "1")),
                        ),
                    ),
                ),
            ),

            # BOTTOM-RIGHT: 3-Tier Killstreaks + Low-Ammo Reload Hint + Equipment + Ammo + Input-Aware D-Pad
            Div(
                :class => "mw2-br-hud",
                Div(
                    :class => "mw2-streak-stack",
                    Div(
                        :class => "streak-row",
                        Symbol("data-streak-row") => "uav",
                        RawHtml(_SVG_UAV_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-uav-pill") => "1",
                            Span(Symbol("data-uav-lbl") => "1", "0/3 UAV"), Span(:class => "hud-keycap", "4")),
                    ),
                    Div(
                        :class => "streak-row",
                        Symbol("data-streak-row") => "strike",
                        RawHtml(_SVG_STRIKE_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-strike-pill") => "1",
                            Span(Symbol("data-strike-lbl") => "1", "0/5 STRIKE"), Span(:class => "hud-keycap", "5")),
                    ),
                    Div(
                        :class => "streak-row",
                        Symbol("data-streak-row") => "harrier",
                        RawHtml(_SVG_HARRIER_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-harrier-pill") => "1",
                            Span(Symbol("data-harrier-lbl") => "1", "0/7 HARRIER"), Span(:class => "hud-keycap", "6")),
                    ),
                ),
                Div(
                    :class => "hud-reload-hint",
                    Symbol("data-reload-hint") => "1",
                    Span("RELOAD"),
                    Span(:class => "hud-keycap", "R"),
                ),
                Div(:class => "reload-bar", Symbol("data-snap-reload-bar") => "1", Div(:class => "reload-fill", Symbol("data-snap-reload-fill") => "1")),
                Div(
                    :class => "mw2-ammo-cluster",
                    Div(
                        :class => "hud-equip-row",
                        Div(
                            :class => "hud-equip-slot",
                            Symbol("data-equip-frag") => "1",
                            RawHtml(_SVG_FRAG_ICO),
                            Span(:class => "hud-equip-cnt", Symbol("data-frag-cnt") => "1", "1"),
                            Span(:class => "hud-keycap", "G"),
                        ),
                        Div(
                            :class => "hud-equip-slot is-tactical",
                            Symbol("data-equip-stun") => "1",
                            RawHtml(_SVG_STUN_ICO),
                            Span(:class => "hud-equip-cnt", Symbol("data-stun-cnt") => "1", "2"),
                            Span(:class => "hud-keycap", "E"),
                        ),
                    ),
                    Div(
                        :class => "mw2-ammo-left",
                        Div(:class => "mw2-ammo-top",
                            Div(:class => "ammo-ticks", Symbol("data-ammo-ticks") => "1"),
                            Span(:class => "mw2-res-num", Symbol("data-snap-res") => "1", "60"),
                        ),
                        Div(:class => "mw2-ammo-sub",
                            Span(:class => "mw2-weap-lbl", Symbol("data-snap-weap-name") => "1", "M4A1 CARBINE"),
                            Span(:class => "mw2-stance-lbl", Symbol("data-hud-stance") => "1", "STAND"),
                        ),
                    ),
                    Div(:class => "mw2-dpad-ring", RawHtml(_SVG_DPAD_CROSS)),
                ),
            ),

            # TAB / BACK Scoreboard
            Div(
                :class => "hud-scoreboard",
                Symbol("data-snap-scoreboard") => "1",
                Div(:class => "sb-title", Symbol("data-sb-title") => "1", "FREE-FOR-ALL  //  OIL YARD  (LIMIT 30)"),
                Table(
                    :class => "sb-table",
                    Thead(Tr(Th("PLAYER"), Th("SCORE"), Th("KILLS"), Th("DEATHS"))),
                    Tbody(Symbol("data-snap-sb-body") => "1"),
                ),
            ),
        ),

        # =====================================================================
        # PAUSE MENU + RIGHT-SIDE MATCH INTEL & COMPACT KEYBINDS
        # =====================================================================
        Div(
            :class => "mw2-screen snap-pause is-hidden",
            Symbol("data-snap-pause") => "1",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "PAUSED"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-resume") => "1",
                        :on_click => () -> set_paused(Int32(0)),
                        Span(:class => "mi-txt", "RESUME GAME"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-change-class") => "1",
                        :on_click => () -> begin set_paused(Int32(0)); set_screen(Int32(5)) end,
                        Span(:class => "mi-txt", "CHOOSE CLASS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-action") => "pause-options", Symbol("data-act") => "pause-options",
                        :on_click => () -> set_screen(Int32(4)),
                        Span(:class => "mi-txt", "OPTIONS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-menu") => "1",
                        :on_click => () -> begin set_paused(Int32(0)); set_screen(Int32(2)) end,
                        Span(:class => "mi-txt", "END GAME"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                ),
            ),
            Div(
                :class => "mw2-pause-right",
                Div(
                    :class => "mw2-pause-intel",
                    Div(
                        :class => "pi-section",
                        Div(:class => "pi-eyebrow", "MATCH INTEL"),
                        Div(
                            :class => "pi-stats-grid",
                            Div(:class => "pi-stat is-accent", Div(:class => "pi-stat-val", Symbol("data-pi-kd") => "1", "0.00"), Div(:class => "pi-stat-lbl", "K/D RATIO")),
                            Div(:class => "pi-stat", Div(:class => "pi-stat-val", Symbol("data-pi-score") => "1", "0"), Div(:class => "pi-stat-lbl", "SCORE")),
                            Div(:class => "pi-stat", Div(:class => "pi-stat-val", Symbol("data-pi-streak") => "1", "0"), Div(:class => "pi-stat-lbl", "STREAK")),
                            Div(:class => "pi-stat", Div(:class => "pi-stat-val", Symbol("data-pi-k") => "1", "0/0"), Div(:class => "pi-stat-lbl", "K / D")),
                        ),
                    ),
                    Div(
                        :class => "pi-section",
                        Div(:class => "pi-eyebrow", "CONTROLS"),
                        Div(
                            :class => "pi-binds-grid",
                            _pi_bind("Move / Jump", "WASD / SPACE"),
                            _pi_bind("Fire / Aim", "LMB / RMB"),
                            _pi_bind("Sprint / Steady", "SHIFT"),
                            _pi_bind("Crouch / Prone", "C / Z"),
                            _pi_bind("Swap Weapon", "Q / 1-4"),
                            _pi_bind("Frag / Stun", "G / E"),
                            _pi_bind("Melee / Reload", "V / R"),
                            _pi_bind("Killstreaks", "4 / 5 / 6"),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 7: VICTORY SCREEN + SORTED MATCH SCOREBOARD
        # =====================================================================
        Div(
            :class => "mw2-screen snap-victory is-hidden",
            Symbol("data-screen") => "VICTORY",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "VICTORY"),
                Div(:class => "mw2-sub-bar", Symbol("data-victory-sub") => "1", "FREE-FOR-ALL • OIL YARD"),
                P(:class => "victory-stats", Symbol("data-snap-victory-stats") => "1", "30 KILLS"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-redeploy") => "1",
                        :on_click => () -> set_screen(Int32(2)),
                        Span(:class => "mi-txt", "RETURN TO LOBBY"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    _mw2_item("victory-main", "MAIN MENU"; on_click = () -> set_screen(Int32(1))),
                ),
            ),
            Div(
                :class => "mw2-victory-right",
                Div(
                    :class => "mw2-victory-board",
                    Div(
                        :class => "vb-header",
                        Div(
                            Div(:class => "vb-eyebrow", "AFTER ACTION REPORT"),
                            Div(:class => "vb-title", Symbol("data-vb-title") => "1", "MATCH STANDINGS"),
                        ),
                        Span(:class => "vb-meta", Symbol("data-vb-meta") => "1", "OIL YARD • FREE-FOR-ALL"),
                    ),
                    Table(
                        :class => "vb-table",
                        Thead(Tr(Th("OPERATOR"), Th(:class => "vb-num", "SCORE"), Th(:class => "vb-num", "KILLS"), Th(:class => "vb-num", "DEATHS"))),
                        Tbody(Symbol("data-victory-sb-body") => "1"),
                    ),
                ),
            ),
        ),

        Span(:class => "sr-only", screen),
    )
end
