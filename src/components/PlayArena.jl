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

# All UI copy & audio/asset tables live strictly in Julia (injected via data-snap-copy; ZERO game tables in JS!)
const _SNAP_COPY_JSON = """{"screens":["TITLE","MAIN","LOBBY","CLASS","OPTIONS","CHOOSE_CLASS","PLAYING","VICTORY"],"mapFiles":["oilyard","concourse","boneyard"],"weapMeshes":["m4_carbine","interceptor_408","ump45_smg","deagle_sidearm"],"optKeys":["sens","layout","invert","vib","vol","perf"],"privKeys":{"map":1,"mode":2,"limit":3,"bots":4},"simpleActs":{"enter-main":[1,1],"main-cac":[3,0],"lobby-cac":[3,0],"choose-cac":[3,0],"main-options":[4,0],"lobby-options":[4,0],"back-title":[1,0],"victory-main":[1,1,-1],"cac-back":[2,0],"opt-back":[2,0],"choose-back":[2,0],"pause-resume":[15,0,1],"pause-class":[17,0,-1],"pause-menu":[18,0,-1],"pause-options":[19,0,-1],"victory-redeploy":[18,0,-1]},"keyBits":[["KeyW",1],["ArrowUp",1],["KeyS",2],["ArrowDown",2],["KeyA",4],["ArrowLeft",4],["KeyD",8],["ArrowRight",8],["Space",16],["ShiftLeft",32],["ShiftRight",32],["KeyC",64],["KeyZ",128],["ControlLeft",128],["KeyR",1024],["Digit1",2048],["Digit2",4096],["Digit3",8192],["Digit4",32768],["Digit5",65536],["Digit6",131072],["KeyF",262144]],"kfWeap":["M4A1","INT.408","UMP-45","DEAGLE","KNIFE","FRAG","STRIKE","HARRIER","FALL"],"roster":[{"tag":"TF141","name":"OPERATOR","rank":70,"title":"JOINED THE CLUB","motto":"SQUAD LEADER","self":true},{"tag":"TF141","name":"GHOST-01","rank":70,"title":"DEAD SILENCE","motto":"OVERWATCH"},{"tag":"RGR","name":"VIPER-02","rank":64,"title":"HEADHUNTER","motto":"FLANKER"},{"tag":"SOG","name":"APEX-03","rank":70,"title":"THE DESTROYER","motto":"POINTMAN"},{"tag":"TF141","name":"RECON-04","rank":52,"title":"SILENT STRIKE","motto":"MID-TOWER"},{"tag":"RGR","name":"TITAN-05","rank":70,"title":"UNSTOPPABLE","motto":"HEAVY ASSAULT"},{"tag":"SOG","name":"ECHO-06","rank":45,"title":"HIGH COMMAND","motto":"SUPPORT"},{"tag":"LIVE","name":"PLAYER-8","rank":70,"title":"SQUADMATE","motto":"ONLINE PLAYER"}],"dom":{"canvas":"[data-snap-canvas]","radar":"[data-snap-radar]","pause":"[data-snap-pause]","perf":"[data-snap-perf]","piKd":"[data-pi-kd]","piScore":"[data-pi-score]","piStreak":"[data-pi-streak]","piK":"[data-pi-k]","victoryStats":"[data-snap-victory-stats]","lobbyCd":"[data-lobby-countdown]","roomCode":"[data-room-code]","rosterSub":"[data-roster-sub]","rosterCount":"[data-roster-count]","ccTag":"[data-cc-tag]","ccRank":"[data-cc-rank]","xh":"[data-snap-crosshair]","respawn":"[data-snap-respawn]","kcFooter":"[data-kc-footer]","domCapFill":"[data-dom-cap-fill]","relBar":"[data-snap-reload-bar]","relFill":"[data-snap-reload-fill]","vig":"[data-snap-vignette]","myBar":"[data-hud-my-bar]","enBar":"[data-hud-en-bar]","hurtArc":"[data-snap-hurt-arc]","timer":"[data-hud-timer]","callsignIn":"[data-callsign-input]","joinCodeIn":"[data-join-code-input]","prBotsVal":"[data-pr-bots]","voteTxt":"[data-lobby-vote-txt]","kcEye":"[data-kc-eye]","kcName":"[data-kc-name]","kcMeta":"[data-kc-meta]","kcHpTxt":"[data-kc-hp-txt]","kcHpFill":"[data-kc-hp-fill]","kcPrompt":"[data-kc-prompt]","kcCardName":"[data-kc-card-name]","kcCardWeap":"[data-kc-card-weap]","csTitle":"[data-cs-title]","csSub":"[data-cs-sub]"},"domAll":{"rosterRows":".roster-row","domPills":"[data-dom-flag]","kfRows":"[data-snap-killfeed] .kf-row","sbRows":"[data-snap-sb-body] tr","victorySbRows":"[data-victory-sb-body] tr","ammoTicks":"[data-ammo-ticks] .ammo-tick"},"dsActs":[["cacSlot",36],["cacWeapon",5],["cacP1",6],["cacP2",7],["cacP3",8],["rosterIdx",20]]}"""

function _snap_brand_lockup(; large::Bool=false)
    Div(
        :class => large ? "snap-brand-lockup is-large" : "snap-brand-lockup",
        RawHtml("""<svg class="snap-svg-mark" viewBox="0 0 100 100" fill="none" aria-hidden="true"><g transform="translate(-3 0)"><rect x="18" y="15" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="28" y="25" width="50" height="50" rx="9" fill="#FBF8F1" stroke="#1c1814" stroke-width="5"/><rect x="38" y="35" width="50" height="50" rx="9" fill="#9a8fcf" stroke="#1c1814" stroke-width="5"/><circle cx="63" cy="60" r="9" fill="#FBF8F1"/></g></svg>"""),
        RawHtml("""<span class="snap-wordmark" aria-label="play.snapshot"><span class="wm-play">play<span class="wm-dot">.</span></span><span class="wm-snap">snap</span><span class="wm-shot">sh<svg class="wm-reticle" viewBox="0 0 28 28" fill="none" aria-hidden="true"><circle cx="14" cy="14" r="7.5" stroke="currentColor" stroke-width="3.0"/><line x1="14" y1="2.2" x2="14" y2="6.6" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="14" y1="21.4" x2="14" y2="25.8" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="2.2" y1="14" x2="6.6" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><line x1="21.4" y1="14" x2="25.8" y2="14" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"/><circle cx="14" cy="14" r="2.0" fill="#cf9f56"/></svg>t</span></span>"""),
    )
end

function _mw2_item(action::String, label; cls=nothing, active::Bool=false, badge::String="A", on_click=nothing)
    c = cls === nothing ? (active ? "mw2-item is-active" : "mw2-item") : cls
    if on_click === nothing
        return Button(
            :type => "button",
            :class => c,
            Symbol("data-act") => action,
            Span(:class => "mi-txt", label),
            Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
            Span(:class => "mi-badge", badge),
        )
    end
    return Button(
        :type => "button",
        :class => c,
        Symbol("data-act") => action,
        :on_click => on_click,
        Span(:class => "mi-txt", label),
        Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
        Span(:class => "mi-badge", badge),
    )
end

function _opt_row(opt_key::String, label::String, val_attr::String, val_node, desc::String; active::Bool=false, cls_node=nothing, on_focus=nothing)
    prev_btn = on_focus === nothing ?
        Button(:type => "button", :class => "opt-step opt-prev", Symbol("data-opt-step") => "prev", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Previous " * label, "‹") :
        Button(:type => "button", :class => "opt-step opt-prev", Symbol("data-opt-step") => "prev", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Previous " * label, :on_click => on_focus, "‹")
    next_btn = on_focus === nothing ?
        Button(:type => "button", :class => "opt-step opt-next", Symbol("data-opt-step") => "next", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Next " * label, "›") :
        Button(:type => "button", :class => "opt-step opt-next", Symbol("data-opt-step") => "next", Symbol("data-opt-target") => opt_key, Symbol("aria-label") => "Next " * label, :on_click => on_focus, "›")
    Div(
        :class => (cls_node !== nothing ? cls_node : (active ? "opt-row is-active" : "opt-row")),
        :role => "button",
        :tabindex => "0",
        Symbol("data-opt") => opt_key,
        Symbol("data-opt-title") => label,
        Symbol("data-opt-desc") => desc,
        Span(:class => "opt-k", label),
        Span(
            :class => "opt-ctrl",
            prev_btn,
            Span(:class => "opt-v", Symbol(val_attr) => "1", val_node),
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

function _pr_rule_row(lbl::String, key::String, val_attr::String, val_node)
    Div(
        :class => "pr-row",
        Span(:class => "pr-lbl", lbl),
        Span(
            :class => "pr-ctrl",
            Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "prev", Symbol("data-pr-key") => key, "‹"),
            Span(:class => "pr-val", Symbol(val_attr) => "1", val_node),
            Button(:type => "button", :class => "pr-step", Symbol("data-pr-step") => "next", Symbol("data-pr-key") => key, "›"),
        ),
    )
end

function _roster_row(idx::Int, tag::String, name::String, rk::String, on_click; is_self::Bool=false, hidden::Bool=false)
    cls = is_self ? "roster-row is-self is-selected" : (hidden ? "roster-row is-hidden-row" : "roster-row")
    Div(
        :class => cls,
        Symbol("data-roster-idx") => string(idx),
        :on_click => on_click,
        Span(:class => "rr-tag", "[" * tag * "]"),
        Span(:class => "rr-name", name),
        Span(:class => "rr-rank", rk),
    )
end

function _pi_bind(desc::String, keycap; key_attr::String="")
    knode = isempty(key_attr) ? Span(:class => "pi-bind-key", keycap) : Span(:class => "pi-bind-key", Symbol(key_attr) => "1", keycap)
    Div(:class => "pi-bind-row", Span(:class => "pi-bind-desc", desc), knode)
end

function _sb_static_rows()
    [Tr(:class => "is-hidden-row", Td(""), Td(:class => "vb-num", "0"), Td(:class => "vb-num", "0"), Td(:class => "vb-num", "0"), Td(:class => "vb-num", "0.00")) for _ in 1:8]
end

function _kf_static_rows()
    [Div(:class => "kf-row is-hidden-row", Span(:class => "kf-self", ""), Span(" "), Span(:class => "kf-weap", ""), Span(" "), Span(:class => "kf-hostile", "")) for _ in 1:4]
end

function _ammo_static_ticks()
    [Span(:class => "ammo-tick is-off") for _ in 1:32]
end

@island function PlayArena()
    # 22 Genuine Therapy.jl reactive WasmGC signals (0..21 synced 1:1 with SnapUIState via _batch_start/_S*/_batch_end)
    screen, set_screen                   = create_signal(Int32(0))
    paused, set_paused                   = create_signal(Int32(0))
    weapon, set_weapon                   = create_signal(Int32(0))
    perk1, set_perk1                     = create_signal(Int32(0))
    perk2, set_perk2                     = create_signal(Int32(0))
    perk3, set_perk3                     = create_signal(Int32(0))
    map_id, set_map_id                   = create_signal(Int32(1))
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
    score_limit, set_score_limit         = create_signal(Int32(30))
    bot_count, set_bot_count             = create_signal(Int32(6))
    vote_done, set_vote_done             = create_signal(Int32(0))
    cac_slot, set_cac_slot               = create_signal(Int32(0))
    # Round 8: Live HUD & Toggleable Controls Signals (indices 22..44, synced directly in WasmGC!)
    controls_open, set_controls_open     = create_signal(Int32(0))
    hud_ads_tog, set_hud_ads_tog         = create_signal(Int32(0))
    hud_weapon, set_hud_weapon           = create_signal(Int32(0))
    hud_stance, set_hud_stance           = create_signal(Int32(0))
    hud_status, set_hud_status           = create_signal(Int32(0))
    hud_scope, set_hud_scope             = create_signal(Int32(0))
    hud_breath, set_hud_breath           = create_signal(Int32(0))
    hud_sb_open, set_hud_sb_open         = create_signal(Int32(0))
    hud_rel_hint, set_hud_rel_hint       = create_signal(Int32(0))
    hud_kc_on, set_hud_kc_on             = create_signal(Int32(0))
    hud_medal_id, set_hud_medal_id       = create_signal(Int32(0))
    hud_dom_flag, set_hud_dom_flag       = create_signal(Int32(0))
    hud_frag_cnt, set_hud_frag_cnt       = create_signal(Int32(1))
    hud_stun_cnt, set_hud_stun_cnt       = create_signal(Int32(2))
    hud_my_kills, set_hud_my_kills       = create_signal(Int32(0))
    hud_en_kills, set_hud_en_kills       = create_signal(Int32(0))
    hud_res_ammo, set_hud_res_ammo       = create_signal(Int32(60))
    hud_uav_st, set_hud_uav_st           = create_signal(Int32(0))
    hud_str_st, set_hud_str_st           = create_signal(Int32(0))
    hud_har_st, set_hud_har_st           = create_signal(Int32(0))
    hud_hitm_st, set_hud_hitm_st         = create_signal(Int32(0))
    hud_streak, set_hud_streak           = create_signal(Int32(0))
    hud_popup_val, set_hud_popup_val     = create_signal(Int32(0))
    in_match_pick, set_in_match_pick     = create_signal(Int32(0))
    hud_class_notice, set_hud_class_notice = create_signal(Int32(0))
    match_outcome, set_match_outcome     = create_signal(Int32(0))
    hud_dom_state, set_hud_dom_state     = create_signal(Int32(0))
    hud_cs_kind, set_hud_cs_kind         = create_signal(Int32(0))
    hud_kc_slow, set_hud_kc_slow         = create_signal(Int32(0))
    hud_acc_mask, set_hud_acc_mask       = create_signal(Int32(0))

    # Pure-Julia WasmGC reactive memos driving live DOM classes & text directly (ZERO dead effects!)
    cls_stage    = create_memo(() -> (screen() == Int32(6) && paused() == Int32(0)) ? "snap-stage screen-play" : (paused() != Int32(0) ? "snap-stage is-paused" : "snap-stage"))
    cls_backdrop = create_memo(() -> (screen() != Int32(0) && screen() != Int32(6)) ? "mw2-backdrop is-active" : "mw2-backdrop")
    cls_perf     = create_memo(() -> (screen() == Int32(6) && paused() == Int32(0) && perf_ov() == Int32(1)) ? "mw2-version-bar snap-perf-pill is-visible" : "mw2-version-bar snap-perf-pill")
    cls_title    = create_memo(() -> screen() == Int32(0) ? "mw2-screen mw2-title-screen" : "mw2-screen mw2-title-screen is-hidden")
    cls_main     = create_memo(() -> screen() == Int32(1) ? "mw2-screen mw2-main-screen" : "mw2-screen mw2-main-screen is-hidden")
    cls_lobby    = create_memo(() -> screen() == Int32(2) ? "mw2-screen mw2-lobby-screen" : "mw2-screen mw2-lobby-screen is-hidden")
    cls_class    = create_memo(() -> screen() == Int32(3) ? "mw2-screen mw2-cac-screen" : "mw2-screen mw2-cac-screen is-hidden")
    cls_options  = create_memo(() -> screen() == Int32(4) ? "mw2-screen mw2-opt-screen" : "mw2-screen mw2-opt-screen is-hidden")
    cls_choose   = create_memo(() -> screen() == Int32(5) ? "mw2-screen mw2-choose-screen" : "mw2-screen mw2-choose-screen is-hidden")
    cls_hud      = create_memo(() -> (screen() == Int32(6) && paused() == Int32(0)) ? (hud_kc_on() == Int32(1) ? "snap-hud is-killcam" : "snap-hud") : "snap-hud is-hidden")
    cls_pause    = create_memo(() -> (screen() == Int32(6) && paused() == Int32(1)) ? "mw2-screen snap-pause" : "mw2-screen snap-pause is-hidden")
    cls_victory  = create_memo(() -> screen() == Int32(7) ? "mw2-screen snap-victory" : "mw2-screen snap-victory is-hidden")
    cls_dom_flags = create_memo(() -> mode_id() == Int32(2) ? "mw2-dom-flags" : "mw2-dom-flags is-hidden")

    cls_bp0 = create_memo(() -> map_id() == Int32(0) ? "" : "is-hidden")
    cls_bp1 = create_memo(() -> map_id() == Int32(1) ? "" : "is-hidden")
    cls_bp2 = create_memo(() -> map_id() == Int32(2) ? "" : "is-hidden")
    txt_map = create_memo(() -> map_id() == Int32(0) ? "OIL YARD" : (map_id() == Int32(1) ? "CONCOURSE" : "BONEYARD"))
    txt_mode = create_memo(() -> mode_id() == Int32(0) ? "FREE-FOR-ALL" : (mode_id() == Int32(1) ? "TEAM DEATHMATCH" : (mode_id() == Int32(2) ? "DOMINATION" : "1V1 DUEL")))
    txt_lobby_title = create_memo(() -> is_private() == Int32(1) ? "PRIVATE MATCH" : (mode_id() == Int32(0) ? "FREE-FOR-ALL" : (mode_id() == Int32(1) ? "TEAM DEATHMATCH" : (mode_id() == Int32(2) ? "DOMINATION" : "1V1 DUEL"))))
    txt_vote = create_memo(() -> vote_done() == Int32(1) ? "MAP VOTED" : "VOTE TO SKIP")

    cls_slot0 = create_memo(() -> cac_slot() == Int32(0) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_slot1 = create_memo(() -> cac_slot() == Int32(1) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_slot2 = create_memo(() -> cac_slot() == Int32(2) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_cp_slot0 = create_memo(() -> (hover_class() == Int32(0) && cac_slot() == Int32(0)) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_cp_slot1 = create_memo(() -> (hover_class() == Int32(0) && cac_slot() == Int32(1)) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_cp_slot2 = create_memo(() -> (hover_class() == Int32(0) && cac_slot() == Int32(2)) ? "cac-slot-tab is-active" : "cac-slot-tab")
    cls_cp_tabs  = create_memo(() -> hover_class() == Int32(0) ? "cac-slot-tabs" : "cac-slot-tabs is-muted")
    cls_w0 = create_memo(() -> weapon() == Int32(0) ? "cac-choice is-active" : "cac-choice")
    cls_w1 = create_memo(() -> weapon() == Int32(1) ? "cac-choice is-active" : "cac-choice")
    cls_w2 = create_memo(() -> weapon() == Int32(2) ? "cac-choice is-active" : "cac-choice")
    txt_weap_name = create_memo(() -> weapon() == Int32(0) ? "M4A1 CARBINE" : (weapon() == Int32(1) ? "INTERCEPTOR .408" : "UMP-45 COMPACT"))
    txt_weap_cls  = create_memo(() -> weapon() == Int32(0) ? "ASSAULT RIFLE" : (weapon() == Int32(1) ? "SNIPER RIFLE" : "SUBMACHINE GUN"))
    txt_weap_desc = create_memo(() -> weapon() == Int32(0) ? "Balanced automatic carbine with open reflex optic and crisp mid-range control." : (weapon() == Int32(1) ? "Bolt-action precision rifle with high-velocity stopping power and clear optics." : "Compact heavy-caliber submachine gun built for fast flanks and tight corners."))

    txt_p1_name = create_memo(() -> perk1() == Int32(0) ? "SLEIGHT OF HAND PRO" : "MARATHON PRO")
    txt_p1_desc = create_memo(() -> perk1() == Int32(0) ? "50% faster reload speed and 1.5x faster aim down sights." : "Unlimited sprint stamina plus faster mantle and ladder climb.")
    txt_p2_name = create_memo(() -> perk2() == Int32(0) ? "STOPPING POWER PRO" : "LIGHTWEIGHT PRO")
    txt_p2_desc = create_memo(() -> perk2() == Int32(0) ? "40% increased bullet damage on every weapon." : "7% faster movement speed and 40% faster sprint-out recovery.")
    txt_p3_name = create_memo(() -> perk3() == Int32(0) ? "STEADY AIM PRO" : "NINJA PRO")
    txt_p3_desc = create_memo(() -> perk3() == Int32(0) ? "35% tighter hip-fire spread and 2x sniper hold-breath." : "Silent footsteps and ladders plus reduced UAV radar visibility.")

    txt_sens = create_memo(() -> begin
        s = sens()
        s == Int32(1) ? "1 (Low)" : (s == Int32(2) ? "2 (Medium)" : (s == Int32(3) ? "3" : (s == Int32(4) ? "4 (High)" : (s == Int32(5) ? "5" : (s == Int32(6) ? "6" : (s == Int32(7) ? "7" : (s == Int32(8) ? "8 (Very High)" : (s == Int32(9) ? "9" : "10 (Insane)"))))))))
    end)
    txt_layout = create_memo(() -> layout() == Int32(0) ? "DEFAULT" : "TACTICAL")
    txt_invert = create_memo(() -> invert_y() == Int32(0) ? "DISABLED" : "ENABLED")
    txt_vib    = create_memo(() -> vib() == Int32(0) ? "DISABLED" : "ENABLED")
    txt_vol = create_memo(() -> begin
        v = vol()
        v == Int32(0) ? "0%" : (v == Int32(1) ? "10%" : (v == Int32(2) ? "20%" : (v == Int32(3) ? "30%" : (v == Int32(4) ? "40%" : (v == Int32(5) ? "50%" : (v == Int32(6) ? "60%" : (v == Int32(7) ? "70%" : (v == Int32(8) ? "80%" : (v == Int32(9) ? "90%" : "100%")))))))))
    end)
    txt_perf = create_memo(() -> perf_ov() == Int32(0) ? "OFF" : "ON")
    txt_bind_crouch = create_memo(() -> layout() == Int32(0) ? "C / Z / CTRL" : "V / Z / CTRL")
    txt_bind_melee  = create_memo(() -> layout() == Int32(0) ? "V / R" : "C / R")

    txt_opt_title = create_memo(() -> begin
        f = focused_opt()
        f == Int32(0) ? "LOOK SENSITIVITY" : (f == Int32(1) ? "BUTTON LAYOUT" : (f == Int32(2) ? "LOOK INVERSION" : (f == Int32(3) ? "CONTROLLER VIBRATION" : (f == Int32(4) ? "MASTER VOLUME" : "PERFORMANCE OVERLAY"))))
    end)
    txt_opt_body = create_memo(() -> begin
        f = focused_opt()
        f == Int32(0) ? "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters." :
        (f == Int32(1) ? "Default places Crouch on B/C and Melee on R3/V. Tactical swaps them so Crouch and Dropshot sit on R3/V for faster gunfights." :
        (f == Int32(2) ? "Inverts vertical pitch look for both mouse and controller right stick." :
        (f == Int32(3) ? "Toggles dual-motor haptic feedback on supported controllers for gunfire, kills, damage, and airstrikes." :
        (f == Int32(4) ? "Controls synthesized gunfire, directional bot fire, hitmarkers, killstreaks, and menu audio cues." :
        "Displays live frame rate, GPU timing, and simulation tick timing during active gameplay."))))
    end)

    txt_cc_title = create_memo(() -> begin
        r = selected_roster()
        r == Int32(0) ? "JOINED THE CLUB" : (r == Int32(1) ? "DEAD SILENCE" : (r == Int32(2) ? "HEADHUNTER" : (r == Int32(3) ? "THE DESTROYER" : (r == Int32(4) ? "SILENT STRIKE" : (r == Int32(5) ? "UNSTOPPABLE" : (r == Int32(6) ? "HIGH COMMAND" : "SQUADMATE"))))))
    end)

    txt_custom_cls = create_memo(() -> cac_slot() == Int32(0) ? "CUSTOM CLASS 1" : (cac_slot() == Int32(1) ? "CUSTOM CLASS 2" : "CUSTOM CLASS 3"))
    txt_cp_title = create_memo(() -> begin
        h = hover_class()
        h == Int32(0) ? (cac_slot() == Int32(0) ? "CUSTOM CLASS 1" : (cac_slot() == Int32(1) ? "CUSTOM CLASS 2" : "CUSTOM CLASS 3")) :
        (h == Int32(1) ? "FIRST RECON" : (h == Int32(2) ? "OVERWATCH" : "BREACHER"))
    end)
    txt_cp_role  = create_memo(() -> hover_class() == Int32(0) ? "CUSTOM LOADOUT" : (hover_class() == Int32(1) ? "ASSAULT" : (hover_class() == Int32(2) ? "RECON SNIPER" : "CLOSE QUARTERS")))
    txt_cp_primary = create_memo(() -> begin
        h = hover_class()
        w = h == Int32(0) ? weapon() : (h == Int32(1) ? Int32(0) : (h == Int32(2) ? Int32(1) : Int32(2)))
        w == Int32(0) ? "M4A1 CARBINE" : (w == Int32(1) ? "INTERCEPTOR .408" : "UMP-45 SMG")
    end)
    txt_cp_primary_cls = create_memo(() -> begin
        h = hover_class()
        w = h == Int32(0) ? weapon() : (h == Int32(1) ? Int32(0) : (h == Int32(2) ? Int32(1) : Int32(2)))
        w == Int32(0) ? "ASSAULT RIFLE" : (w == Int32(1) ? "SNIPER RIFLE" : "SUBMACHINE GUN")
    end)
    txt_cp_p1 = create_memo(() -> begin
        h = hover_class()
        p = h == Int32(0) ? perk1() : (h == Int32(1) ? Int32(0) : (h == Int32(2) ? Int32(0) : Int32(1)))
        p == Int32(0) ? "SLEIGHT OF HAND PRO" : "MARATHON PRO"
    end)
    txt_cp_p2 = create_memo(() -> begin
        h = hover_class()
        p = h == Int32(0) ? perk2() : (h == Int32(1) ? Int32(0) : (h == Int32(2) ? Int32(0) : Int32(1)))
        p == Int32(0) ? "STOPPING POWER PRO" : "LIGHTWEIGHT PRO"
    end)
    txt_cp_p3 = create_memo(() -> begin
        h = hover_class()
        p = h == Int32(0) ? perk3() : (h == Int32(1) ? Int32(0) : (h == Int32(2) ? Int32(0) : Int32(1)))
        p == Int32(0) ? "STEADY AIM PRO" : "NINJA PRO"
    end)
    txt_map_mode = create_memo(() -> begin
        m = map_id()
        g = mode_id()
        m == Int32(0) ? (g == Int32(0) ? "OIL YARD • FREE-FOR-ALL" : (g == Int32(1) ? "OIL YARD • TEAM DEATHMATCH" : (g == Int32(2) ? "OIL YARD • DOMINATION" : "OIL YARD • 1V1 DUEL"))) :
        (m == Int32(1) ? (g == Int32(0) ? "CONCOURSE • FREE-FOR-ALL" : (g == Int32(1) ? "CONCOURSE • TEAM DEATHMATCH" : (g == Int32(2) ? "CONCOURSE • DOMINATION" : "CONCOURSE • 1V1 DUEL"))) :
        (g == Int32(0) ? "BONEYARD • FREE-FOR-ALL" : (g == Int32(1) ? "BONEYARD • TEAM DEATHMATCH" : (g == Int32(2) ? "BONEYARD • DOMINATION" : "BONEYARD • 1V1 DUEL"))))
    end)
    cls_opt0 = create_memo(() -> focused_opt() == Int32(0) ? "opt-row is-active" : "opt-row")
    cls_opt1 = create_memo(() -> focused_opt() == Int32(1) ? "opt-row is-active" : "opt-row")
    cls_opt2 = create_memo(() -> focused_opt() == Int32(2) ? "opt-row is-active" : "opt-row")
    cls_opt3 = create_memo(() -> focused_opt() == Int32(3) ? "opt-row is-active" : "opt-row")
    cls_opt4 = create_memo(() -> focused_opt() == Int32(4) ? "opt-row is-active" : "opt-row")
    cls_opt5 = create_memo(() -> focused_opt() == Int32(5) ? "opt-row is-active" : "opt-row")

    # Round 8 + Wave 9: Live HUD, Splash Queue, 4-State Hitmarker, Callsign Slide-Down & Dynamic AAR Memos
    cls_controls    = create_memo(() -> (screen() == Int32(6) && paused() == Int32(0) && controls_open() == Int32(1) && hud_scope() == Int32(0) && hud_kc_on() == Int32(0)) ? "hud-controls-pop is-open" : "hud-controls-pop")
    cls_ctrl_chip   = create_memo(() -> (hud_scope() == Int32(1) || hud_kc_on() == Int32(1)) ? "hud-top-right is-hidden" : (controls_open() == Int32(1) ? "hud-top-right is-open" : "hud-top-right"))
    cls_ads_pill    = create_memo(() -> hud_ads_tog() == Int32(1) ? "hud-ads-pill is-active" : "hud-ads-pill")
    cls_scope       = create_memo(() -> hud_scope() == Int32(1) ? "mw2-scope-overlay is-active" : "mw2-scope-overlay")
    cls_breath      = create_memo(() -> hud_scope() == Int32(1) ? (hud_breath() == Int32(1) ? "scope-breath is-active is-holding" : "scope-breath is-active") : "scope-breath")
    txt_breath_pre  = create_memo(() -> hud_breath() == Int32(1) ? "STEADY" : "HOLD")
    txt_breath_post = create_memo(() -> hud_breath() == Int32(1) ? "" : "TO STEADY")
    cls_hitm        = create_memo(() -> begin
        h = hud_hitm_st()
        h == Int32(4) ? "hud-hitmarker is-active is-kill is-head" : (h == Int32(3) ? "hud-hitmarker is-active is-kill" : (h == Int32(2) ? "hud-hitmarker is-active is-head" : (h == Int32(1) ? "hud-hitmarker is-active" : "hud-hitmarker")))
    end)
    cls_medal       = create_memo(() -> begin
        m = hud_medal_id()
        m <= Int32(0) ? "hud-medal" : (m >= Int32(11) && m <= Int32(15) ? "hud-medal is-active is-streak" : (m >= Int32(21) ? "hud-medal is-active is-phase" : "hud-medal is-active"))
    end)
    txt_medal       = create_memo(() -> begin
        m = hud_medal_id()
        m == Int32(1) ? "FIRST BLOOD" : (m == Int32(2) ? "HEADSHOT" : (m == Int32(3) ? "DOUBLE KILL" : (m == Int32(4) ? "MULTI KILL" : (m == Int32(5) ? "QUICKSCOPE" : (m == Int32(11) ? "UAV READY" : (m == Int32(13) ? "PRECISION AIRSTRIKE" : (m == Int32(15) ? "HARRIER STRIKE" : (m == Int32(21) ? "MATCH STARTED" : (m == Int32(22) ? "ONE MINUTE REMAINING" : (m == Int32(23) ? "30 SECONDS REMAINING" : (m == Int32(25) ? "OBJECTIVE SECURED" : "")))))))))))
    end)
    txt_medal_sub   = create_memo(() -> begin
        m = hud_medal_id()
        m == Int32(1) ? "FIRST STRIKE ELIMINATION" : (m == Int32(2) ? "PRECISION KILL (+100)" : (m == Int32(3) ? "RAPID ELIMINATIONS" : (m == Int32(4) ? "UNSTOPPABLE FEED" : (m == Int32(5) ? "ONE SHOT ONE KILL" : (m == Int32(11) ? "3 KILL STREAK • PRESS [4]" : (m == Int32(13) ? "5 KILL STREAK • PRESS [5]" : (m == Int32(15) ? "7 KILL STREAK • PRESS [6]" : (m == Int32(21) ? "WEAPONS FREE • ELIMINATE HOSTILES" : (m == Int32(22) ? "FINAL MINUTE" : (m == Int32(23) ? "PUSH FOR THE WIN" : (m == Int32(25) ? "+150 CAPTURE BONUS" : "")))))))))))
    end)
    cls_popup       = create_memo(() -> hud_popup_val() > Int32(0) ? "hud-popup is-active" : "hud-popup")
    txt_popup       = create_memo(() -> begin
        v = hud_popup_val()
        v >= Int32(200) ? "+200" : (v >= Int32(150) ? "+150" : (v >= Int32(100) ? "+100" : "+50"))
    end)
    txt_acc_tag     = create_memo(() -> begin
        am = hud_acc_mask()
        (am & Int32(32)) != Int32(0) ? "FLAG CAPTURE" : ((am & Int32(16)) != Int32(0) ? "FIRST BLOOD" : ((am & Int32(8)) != Int32(0) ? "BUZZKILL" : ((am & Int32(4)) != Int32(0) ? "PAYBACK" : ((am & Int32(64)) != Int32(0) ? "QUICKSCOPE" : ((am & Int32(128)) != Int32(0) ? "WALLBANG" : ((am & Int32(2)) != Int32(0) ? "LONGSHOT" : ((am & Int32(1)) != Int32(0) ? "HEADSHOT" : "")))))))
    end)
    cls_dom_cap     = create_memo(() -> hud_dom_flag() > Int32(0) ? (hud_dom_state() == Int32(3) ? "dom-cap-bar is-active is-contested" : "dom-cap-bar is-active") : "dom-cap-bar")
    txt_dom_cap     = create_memo(() -> begin
        f = hud_dom_flag(); ds = hud_dom_state()
        fn = f == Int32(1) ? "ALPHA" : (f == Int32(2) ? "BRAVO" : "CHARLIE")
        ds == Int32(3) ? "CONTESTED" : (ds == Int32(2) ? (f == Int32(1) ? "NEUTRALIZING ALPHA" : (f == Int32(2) ? "NEUTRALIZING BRAVO" : "NEUTRALIZING CHARLIE")) : (f == Int32(1) ? "CAPTURING ALPHA" : (f == Int32(2) ? "CAPTURING BRAVO" : "CAPTURING CHARLIE")))
    end)
    cls_kc_bar      = create_memo(() -> hud_kc_on() == Int32(1) ? "mw2-killcam-bar is-active" : "mw2-killcam-bar")
    txt_kc_badge    = create_memo(() -> hud_kc_slow() == Int32(1) ? "SLOW-MO" : "LIVE REPLAY")
    cls_kc_badge    = create_memo(() -> hud_kc_slow() == Int32(1) ? "kc-badge is-slowmo" : "kc-badge")
    cls_hud_status  = create_memo(() -> hud_status() > Int32(0) ? "mw2-status is-win" : (hud_status() < Int32(0) ? "mw2-status is-lose" : "mw2-status is-tie"))
    txt_hud_status  = create_memo(() -> hud_status() > Int32(0) ? "WINNING" : (hud_status() < Int32(0) ? "LOSING" : "TIED"))
    cls_rel_hint    = create_memo(() -> hud_rel_hint() > Int32(0) ? (hud_rel_hint() == Int32(3) ? "hud-reload-hint is-active is-empty" : "hud-reload-hint is-active") : "hud-reload-hint")
    txt_rel_hint    = create_memo(() -> hud_rel_hint() == Int32(3) ? "NO AMMO" : (hud_rel_hint() == Int32(2) ? "LOW AMMO" : "RELOAD"))
    cls_rel_key     = create_memo(() -> hud_rel_hint() == Int32(1) ? "hud-keycap" : "hud-keycap is-hidden")
    cls_class_notice = create_memo(() -> hud_class_notice() == Int32(1) ? "hud-class-notice is-active" : "hud-class-notice")
    cls_cs_slide    = create_memo(() -> hud_cs_kind() > Int32(0) ? (hud_cs_kind() == Int32(5) ? "hud-cs-slide is-active is-hostile" : "hud-cs-slide is-active") : "hud-cs-slide")
    cls_choose_cac  = create_memo(() -> in_match_pick() == Int32(1) ? "mw2-item is-hidden" : "mw2-item")
    txt_cp_eyebrow  = create_memo(() -> in_match_pick() == Int32(1) ? "NEXT SPAWN LOADOUT" : "DEPLOY LOADOUT")
    txt_victory_hdr = create_memo(() -> match_outcome() > Int32(0) ? "VICTORY" : (match_outcome() < Int32(0) ? "DEFEAT" : "DRAW"))
    cls_victory_hdr = create_memo(() -> match_outcome() > Int32(0) ? "mw2-col-header is-victory" : (match_outcome() < Int32(0) ? "mw2-col-header is-defeat" : "mw2-col-header is-draw"))
    cls_eq_frag     = create_memo(() -> hud_frag_cnt() <= Int32(0) ? "hud-equip-slot is-empty" : "hud-equip-slot")
    cls_eq_stun     = create_memo(() -> hud_stun_cnt() <= Int32(0) ? "hud-equip-slot is-tactical is-empty" : "hud-equip-slot is-tactical")
    txt_hud_weap    = create_memo(() -> hud_weapon() == Int32(0) ? "M4A1 CARBINE" : (hud_weapon() == Int32(1) ? "INTERCEPTOR" : (hud_weapon() == Int32(2) ? "UMP-45" : "DESERT EAGLE")))
    txt_hud_stance  = create_memo(() -> hud_stance() == Int32(0) ? "STAND" : (hud_stance() == Int32(1) ? "CROUCH" : "PRONE"))
    cls_sb          = create_memo(() -> hud_sb_open() == Int32(1) ? "hud-scoreboard is-active" : "hud-scoreboard")
    cls_uav_row     = create_memo(() -> hud_uav_st() == Int32(2) ? "streak-row is-active" : (hud_uav_st() == Int32(1) ? "streak-row is-ready" : "streak-row"))
    cls_str_row     = create_memo(() -> hud_str_st() == Int32(2) ? "streak-row is-active" : (hud_str_st() == Int32(1) ? "streak-row is-ready" : "streak-row"))
    cls_har_row     = create_memo(() -> hud_har_st() == Int32(2) ? "streak-row is-active" : (hud_har_st() == Int32(1) ? "streak-row is-ready" : "streak-row"))
    txt_uav_lbl     = create_memo(() -> begin
        st = hud_uav_st(); k = hud_streak()
        st == Int32(2) ? "UAV ACTIVE" : (st == Int32(1) ? "UAV READY" : (k == Int32(0) ? "0/3 UAV" : (k == Int32(1) ? "1/3 UAV" : (k == Int32(2) ? "2/3 UAV" : "3/3 UAV"))))
    end)
    txt_str_lbl     = create_memo(() -> begin
        st = hud_str_st(); k = hud_streak()
        st == Int32(2) ? "STRIKE ACTIVE" : (st == Int32(1) ? "STRIKE READY" : (k == Int32(0) ? "0/5 STRIKE" : (k == Int32(1) ? "1/5 STRIKE" : (k == Int32(2) ? "2/5 STRIKE" : (k == Int32(3) ? "3/5 STRIKE" : (k == Int32(4) ? "4/5 STRIKE" : "5/5 STRIKE"))))))
    end)
    txt_har_lbl     = create_memo(() -> begin
        st = hud_har_st(); k = hud_streak()
        st == Int32(2) ? "HARRIER ACTIVE" : (st == Int32(1) ? "HARRIER READY" : (k == Int32(0) ? "0/7 HARRIER" : (k == Int32(1) ? "1/7 HARRIER" : (k == Int32(2) ? "2/7 HARRIER" : (k == Int32(3) ? "3/7 HARRIER" : (k == Int32(4) ? "4/7 HARRIER" : (k == Int32(5) ? "5/7 HARRIER" : (k == Int32(6) ? "6/7 HARRIER" : "7/7 HARRIER"))))))))
    end)

    Div(
        :class => cls_stage,
        Symbol("data-snap-arena") => "1",
        Symbol("data-snap-build") => "r8-pure-julia-host-ffi",
        Symbol("data-snap-copy") => _SNAP_COPY_JSON,

        # Full-viewport WebGPU 4x MSAA HDR 3D Arena Canvas
        Canvas(
            :class => "snap-canvas",
            Symbol("data-snap-canvas") => "1",
        ),

        # Warm charcoal menu backdrop over live sunlit arena flythrough
        Div(:class => cls_backdrop, Symbol("data-mw2-backdrop") => "1"),

        # Opt-in Perf Overlay (hidden unless perf_ov == 1 AND live gameplay)
        Div(
            :class => cls_perf,
            Span(:class => "ver-perf", Symbol("data-snap-perf") => "1", "-- FPS"),
            Span(:class => "sr-only", Symbol("data-snap-backend") => "1", "WebGPU 4x MSAA HDR • WasmGC"),
        ),

        # =====================================================================
        # SCREEN 0: TITLE SCREEN + RECOLLECT.JL OPERATOR ACCESS GATE
        # =====================================================================
        Div(
            :class => cls_title,
            Symbol("data-screen") => "TITLE",
            Div(
                :class => "title-center rc-title-stack",
                _snap_brand_lockup(; large=true),
                Div(
                    :class => "rc-stack-strip",
                    Span(:class => "rc-stack-chip", "WasmTarget.jl"),
                    Span(:class => "rc-stack-chip", "Therapy.jl"),
                    Span(:class => "rc-stack-chip", "Snapshot.jl"),
                    Span(
                        :class => "rc-stack-chip rc-sync-pill",
                        Symbol("data-rc-sync-pill") => "1",
                        Span(:class => "rc-sync-dot"),
                        Span(Symbol("data-rc-sync-txt") => "1", "CONNECTING SQLITE..."),
                    ),
                ),
                Div(
                    :class => "rc-gate-card",
                    Div(
                        :class => "rc-returning is-hidden",
                        Symbol("data-rc-returning") => "1",
                        Div(:class => "rc-ret-kicker", "OPERATOR SESSION READY"),
                        Div(:class => "rc-ret-tag", Symbol("data-rc-ret-tag") => "1", "[TF141] OPERATOR"),
                        Div(:class => "rc-ret-sub", Symbol("data-rc-ret-sub") => "1", "Persisted in Recollect.jl SQLite"),
                        Div(
                            :class => "rc-ret-actions",
                            Button(
                                :type => "button",
                                :class => "rc-btn rc-btn-primary",
                                Symbol("data-rc-act") => "enter-arena",
                                "ENTER ARENA",
                            ),
                            Button(
                                :type => "button",
                                :class => "rc-btn rc-btn-ghost",
                                Symbol("data-rc-act") => "switch-account",
                                "SWITCH ACCOUNT",
                            ),
                        ),
                    ),
                    Div(
                        :class => "rc-auth-box",
                        Symbol("data-rc-auth-box") => "1",
                        Div(
                            :class => "rc-tabs",
                            Button(
                                :type => "button",
                                :class => "rc-tab is-active",
                                Symbol("data-rc-tab") => "signin",
                                "SIGN IN",
                            ),
                            Button(
                                :type => "button",
                                :class => "rc-tab",
                                Symbol("data-rc-tab") => "register",
                                "CREATE GAMERTAG",
                            ),
                        ),
                        Div(:class => "rc-auth-msg is-hidden", Symbol("data-rc-auth-msg") => "1", ""),
                        Form(
                            :class => "rc-form",
                            :autocomplete => "on",
                            Symbol("data-rc-form") => "signin",
                            Div(
                                :class => "rc-field",
                                Label(:class => "rc-label", :for => "rc-signin-email", "OPERATOR EMAIL"),
                                Input(
                                    :id => "rc-signin-email",
                                    :type => "email",
                                    :name => "email",
                                    :autocomplete => "email",
                                    :inputmode => "email",
                                    :class => "rc-input",
                                    :placeholder => "operator@domain.com",
                                    :required => true,
                                    Symbol("data-rc-signin-email") => "1",
                                ),
                            ),
                            Div(:class => "rc-signin-preview is-hidden", Symbol("data-rc-signin-preview") => "1", ""),
                            Button(:type => "submit", :class => "rc-btn rc-btn-primary", Symbol("data-rc-signin-submit") => "1", "SEND SIGN-IN CODE"),
                        ),
                        Form(
                            :class => "rc-form is-hidden",
                            :autocomplete => "on",
                            Symbol("data-rc-form") => "register",
                            Div(
                                :class => "rc-field",
                                Label(:class => "rc-label", :for => "rc-reg-email", "EMAIL"),
                                Input(
                                    :id => "rc-reg-email",
                                    :type => "email",
                                    :name => "email",
                                    :autocomplete => "email",
                                    :inputmode => "email",
                                    :class => "rc-input",
                                    :placeholder => "operator@domain.com",
                                    :required => true,
                                    Symbol("data-rc-reg-email") => "1",
                                ),
                            ),
                            Div(
                                :class => "rc-field-row",
                                Div(
                                    :class => "rc-field rc-field-grow",
                                    Label(:class => "rc-label", :for => "rc-reg-tag", "GAMERTAG"),
                                    Input(
                                        :id => "rc-reg-tag",
                                        :type => "text",
                                        :name => "username",
                                        :autocomplete => "username",
                                        :maxlength => "16",
                                        :class => "rc-input rc-input-upper",
                                        :placeholder => "GHOST_01",
                                        :required => true,
                                        Symbol("data-rc-reg-tag") => "1",
                                    ),
                                ),
                                Div(
                                    :class => "rc-field rc-field-clan",
                                    Label(:class => "rc-label", :for => "rc-reg-clan", "CLAN"),
                                    Input(
                                        :id => "rc-reg-clan",
                                        :type => "text",
                                        :name => "clan",
                                        :maxlength => "5",
                                        :value => "TF141",
                                        :class => "rc-input rc-input-upper",
                                        :placeholder => "TF141",
                                        Symbol("data-rc-reg-clan") => "1",
                                    ),
                                ),
                            ),
                            Div(:class => "rc-tag-hint", Symbol("data-rc-tag-hint") => "1", "2 to 16 chars (A-Z, 0-9, _ -)"),
                            Button(:type => "submit", :class => "rc-btn rc-btn-primary", Symbol("data-rc-reg-submit") => "1", "SEND VERIFICATION CODE"),
                        ),
                        Form(
                            :class => "rc-form rc-verify-form is-hidden",
                            :autocomplete => "on",
                            Symbol("data-rc-form") => "verify",
                            Div(:class => "rc-verify-kicker", Symbol("data-rc-verify-kicker") => "1", "EMAIL VERIFICATION"),
                            Div(:class => "rc-verify-target", Symbol("data-rc-verify-target") => "1", "Enter the 6-digit code sent to your email."),
                            Div(
                                :class => "rc-dev-notice is-hidden",
                                Symbol("data-rc-dev-notice") => "1",
                                Span(Symbol("data-rc-dev-notice-txt") => "1", ""),
                                A(
                                    :class => "rc-dev-link",
                                    :href => "/api/dev/outbox",
                                    :target => "_blank",
                                    :rel => "noopener noreferrer",
                                    Symbol("data-rc-dev-outbox-link") => "1",
                                    "PREVIEW EMAIL",
                                ),
                            ),
                            Div(
                                :class => "rc-field",
                                Label(:class => "rc-label", :for => "rc-verify-code", "6-DIGIT CODE"),
                                Input(
                                    :id => "rc-verify-code",
                                    :type => "text",
                                    :name => "one-time-code",
                                    :inputmode => "numeric",
                                    :autocomplete => "one-time-code",
                                    :maxlength => "7",
                                    :class => "rc-input rc-input-otp",
                                    :placeholder => "000 000",
                                    :required => true,
                                    Symbol("data-rc-verify-code") => "1",
                                ),
                            ),
                            Button(:type => "submit", :class => "rc-btn rc-btn-primary", Symbol("data-rc-verify-submit") => "1", "VERIFY & ENTER ARENA"),
                            Div(
                                :class => "rc-verify-actions",
                                Button(
                                    :type => "button",
                                    :class => "rc-mini-btn",
                                    Symbol("data-rc-act") => "resend-code",
                                    "RESEND CODE",
                                ),
                                Button(
                                    :type => "button",
                                    :class => "rc-mini-btn",
                                    Symbol("data-rc-act") => "cancel-verify",
                                    "CHANGE EMAIL",
                                ),
                            ),
                        ),
                        Div(:class => "rc-divider", Span("OR")),
                        Button(
                            :type => "button",
                            :class => "rc-btn rc-btn-guest",
                            Symbol("data-rc-act") => "continue-guest",
                            "CONTINUE AS GUEST",
                        ),
                    ),
                ),
            ),
            Div(:class => "mw2-esrb", "play.snapshot.show"),
        ),

        # =====================================================================
        # SCREEN 1: MULTIPLAYER MAIN MENU
        # =====================================================================
        Div(
            :class => cls_main,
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
                    _mw2_item("back-title", "OPERATOR ACCESS";
                        on_click = () -> set_screen(Int32(0))),
                ),
                Div(:class => "mw2-esrb-left", "play.snapshot.show"),
            ),
            Div(
                :class => "mw2-main-right",
                _snap_brand_lockup(),
                Div(
                    :class => "mw2-identity-card rc-dossier-card",
                    Div(
                        :class => "rc-dossier-top",
                        Div(
                            :class => "rc-dossier-id",
                            Div(:class => "rc-dossier-tag", Symbol("data-rc-card-tag") => "1", "[TF141] OPERATOR"),
                            Div(
                                :class => "rc-dossier-email-row",
                                Span(:class => "rc-dossier-email", Symbol("data-rc-card-email") => "1", "GUEST SESSION (UNSAVED)"),
                                Span(:class => "rc-verified-badge is-hidden", Symbol("data-rc-verified-badge") => "1", "VERIFIED"),
                            ),
                        ),
                        Span(
                            :class => "rc-sync-pill",
                            Symbol("data-rc-sync-pill") => "1",
                            Span(:class => "rc-sync-dot"),
                            Span(Symbol("data-rc-sync-txt") => "1", "SQLITE"),
                        ),
                    ),
                    Div(
                        :class => "rc-rank-row",
                        Span(:class => "rc-rank-lbl", Symbol("data-rc-card-rank") => "1", "LV 1 • PRIVATE"),
                        Div(:class => "rc-xp-track", Div(:class => "rc-xp-fill", Symbol("data-rc-xp-fill") => "1")),
                    ),
                    Div(
                        :class => "rc-stats-grid",
                        Div(:class => "rc-stat-cell", Span(:class => "rc-stat-val", Symbol("data-rc-stat-kills") => "1", "0"), Span(:class => "rc-stat-lbl", "KILLS")),
                        Div(:class => "rc-stat-cell", Span(:class => "rc-stat-val", Symbol("data-rc-stat-kd") => "1", "0.00"), Span(:class => "rc-stat-lbl", "K/D")),
                        Div(:class => "rc-stat-cell", Span(:class => "rc-stat-val", Symbol("data-rc-stat-wins") => "1", "0"), Span(:class => "rc-stat-lbl", "WINS")),
                        Div(:class => "rc-stat-cell", Span(:class => "rc-stat-val", Symbol("data-rc-stat-matches") => "1", "0"), Span(:class => "rc-stat-lbl", "MATCHES")),
                    ),
                    Div(
                        :class => "rc-card-actions",
                        Button(
                            :type => "button",
                            :class => "rc-mini-btn rc-mini-gold",
                            Symbol("data-rc-act") => "upgrade-guest",
                            "CLAIM GAMERTAG",
                        ),
                        Button(
                            :type => "button",
                            :class => "rc-mini-btn",
                            Symbol("data-rc-act") => "switch-account",
                            "SWITCH ACCOUNT",
                        ),
                    ),
                    Div(
                        :class => "rc-welcome-banner is-hidden",
                        Symbol("data-rc-welcome-banner") => "1",
                        Span(Symbol("data-rc-welcome-txt") => "1", ""),
                        A(
                            :class => "rc-dev-link is-hidden",
                            :href => "/api/dev/outbox",
                            :target => "_blank",
                            :rel => "noopener noreferrer",
                            Symbol("data-rc-welcome-link") => "1",
                            "VIEW EMAIL",
                        ),
                    ),
                    Div(:class => "id-eyebrow id-eyebrow-gap", "JOIN ROOM CODE"),
                    Div(
                        :class => "id-join-row",
                        Input(
                            :type => "text",
                            :class => "id-input id-code-input",
                            :maxlength => "12",
                            :placeholder => "CODE / PUBLIC",
                            Symbol("data-join-code-input") => "1",
                            Symbol("aria-label") => "Room Code",
                        ),
                        Button(
                            :type => "button",
                            :class => "id-join-btn",
                            Symbol("data-act") => "join-room-code",
                            "JOIN",
                        ),
                    ),
                ),
                Div(
                    :class => "rc-lb-card",
                    Div(
                        :class => "rc-lb-head",
                        Div(
                            :class => "rc-lb-tabs",
                            Button(:type => "button", :class => "rc-lb-tab is-active", Symbol("data-rc-lbtab") => "leaders", "LEADERBOARD"),
                            Button(:type => "button", :class => "rc-lb-tab", Symbol("data-rc-lbtab") => "history", "MY MATCHES"),
                        ),
                        Span(:class => "rc-engine-meta", Symbol("data-rc-engine-meta") => "1", "SQLite WAL"),
                    ),
                    Div(:class => "rc-lb-rows", Symbol("data-rc-lb-rows") => "1"),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 2: PRE-GAME MULTIPLAYER LOBBY (PUBLIC & PRIVATE ROOMS)
        # =====================================================================
        Div(
            :class => cls_lobby,
            Symbol("data-screen") => "LOBBY",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", Symbol("data-lobby-title") => "1", txt_lobby_title),
                Div(:class => "mw2-lobby-status", Symbol("data-lobby-countdown") => "1", "MATCH STARTING IN 0:10"),
                Div(
                    :class => "mw2-menu-list is-compact",
                    _mw2_item("lobby-start", "START MATCH"; active=true),
                    _mw2_item("lobby-cac", "CREATE A CLASS";
                        on_click = () -> set_screen(Int32(3))),
                    Button(
                        :type => "button",
                        :class => BindBool(is_private, "mw2-item", "mw2-item is-hidden"),
                        Symbol("data-act") => "lobby-vote",
                        Span(:class => "mi-txt", Symbol("data-lobby-vote-txt") => "1", txt_vote),
                        Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)),
                        Span(:class => "mi-badge", "A"),
                    ),
                    Div(:class => "mw2-hr"),
                    _mw2_item("lobby-options", "OPTIONS";
                        on_click = () -> set_screen(Int32(4))),
                ),
                Div(
                    :class => "mw2-map-card",
                    Div(
                        :class => "map-thumb",
                        Div(:class => cls_bp0, Symbol("data-map-bp") => "0", RawHtml(_SVG_OILYARD_BLUEPRINT)),
                        Div(:class => cls_bp1, Symbol("data-map-bp") => "1", RawHtml(_SVG_CONCOURSE_BLUEPRINT)),
                        Div(:class => cls_bp2, Symbol("data-map-bp") => "2", RawHtml(_SVG_BONEYARD_BLUEPRINT)),
                    ),
                    Div(
                        :class => "map-caption",
                        Span(:class => "map-name", Symbol("data-lobby-map-name") => "1", txt_map),
                        Span(:class => "map-mode", Symbol("data-lobby-mode-name") => "1", txt_mode),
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
                Div(
                    :class => "mw2-room-pill",
                    Symbol("data-room-pill") => "1",
                    Span(:class => "room-pill-lbl", "ROOM"),
                    Span(:class => "room-pill-code", Symbol("data-room-code") => "1", "PUBLIC"),
                    Button(
                        :type => "button",
                        :class => "room-pill-btn",
                        Symbol("data-act") => "copy-room-link",
                        "COPY LINK",
                    ),
                ),
                Div(
                    :class => "roster-header",
                    Span(Symbol("data-roster-count") => "1", "7 PLAYERS (8 MAX)"),
                    Span(:class => "rh-sub", Symbol("data-roster-sub") => "1", "1 human in room"),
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
                    _roster_row(7, "LIVE",  "PLAYER-8", "70", () -> set_selected_roster(Int32(7)); hidden=true),
                ),
                Div(
                    :class => BindBool(is_private, "mw2-private-rules is-hidden", "mw2-private-rules"),
                    Symbol("data-private-rules") => "1",
                    Div(
                        :class => "pr-header",
                        Span(:class => "pr-eyebrow", "MATCH RULES"),
                        Span(:class => "pr-badge", "HOST CONTROLS"),
                    ),
                    Div(
                        :class => "pr-grid",
                        _pr_rule_row("MAP", "map", "data-pr-map", txt_map),
                        _pr_rule_row("MODE", "mode", "data-pr-mode", txt_mode),
                        _pr_rule_row("SCORE LIMIT", "limit", "data-pr-limit", score_limit),
                        _pr_rule_row("BOTS", "bots", "data-pr-bots", bot_count),
                    ),
                ),
                Div(
                    :class => "calling-card",
                    Div(:class => "cc-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
                    Div(
                        :class => "cc-body",
                        Div(:class => "cc-title", Symbol("data-cc-title") => "1", txt_cc_title),
                        Div(:class => "cc-meta",
                            Span(:class => "cc-tag", Symbol("data-cc-tag") => "1", "[TF141] OPERATOR"),
                            Span(:class => "cc-rank", Symbol("data-cc-rank") => "1", "LV 70 • SQUAD LEADER"),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 3: CREATE A CLASS (3 REAL LOADOUT SLOTS + FROSTED BAND + PERKS)
        # =====================================================================
        Div(
            :class => cls_class,
            Symbol("data-screen") => "CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CREATE A CLASS"),
                Div(:class => "mw2-sub-bar", "PRIMARY WEAPON"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => cls_w0, Symbol("data-cac-weapon") => "0",
                        :on_click => () -> set_weapon(Int32(0)), Span("M4A1 CARBINE")),
                    Button(:type => "button", :class => cls_w1, Symbol("data-cac-weapon") => "1",
                        :on_click => () -> set_weapon(Int32(1)), Span("INTERCEPTOR .408")),
                    Button(:type => "button", :class => cls_w2, Symbol("data-cac-weapon") => "2",
                        :on_click => () -> set_weapon(Int32(2)), Span("UMP-45")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 1"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => BindBool(perk1, "cac-choice is-active", "cac-choice"), Symbol("data-cac-p1") => "0",
                        :on_click => () -> set_perk1(Int32(0)), Span("SLEIGHT OF HAND PRO")),
                    Button(:type => "button", :class => BindBool(perk1, "cac-choice", "cac-choice is-active"), Symbol("data-cac-p1") => "1",
                        Span("MARATHON PRO")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 2"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => BindBool(perk2, "cac-choice is-active", "cac-choice"), Symbol("data-cac-p2") => "0",
                        Span("STOPPING POWER PRO")),
                    Button(:type => "button", :class => BindBool(perk2, "cac-choice", "cac-choice is-active"), Symbol("data-cac-p2") => "1",
                        Span("LIGHTWEIGHT PRO")),
                ),
                Div(:class => "mw2-sub-bar", "PERK 3"),
                Div(
                    :class => "cac-list",
                    Button(:type => "button", :class => BindBool(perk3, "cac-choice is-active", "cac-choice"), Symbol("data-cac-p3") => "0",
                        Span("STEADY AIM PRO")),
                    Button(:type => "button", :class => BindBool(perk3, "cac-choice", "cac-choice is-active"), Symbol("data-cac-p3") => "1",
                        Span("NINJA PRO")),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(
                        :type => "button", :class => "mw2-back-btn", Symbol("data-act") => "cac-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),

            Div(
                :class => "mw2-cac-right",
                Div(
                    :class => "cac-slot-tabs",
                    Button(:type => "button", :class => cls_slot0, Symbol("data-cac-slot") => "0",
                        :on_click => () -> set_cac_slot(Int32(0)), "CUSTOM 1"),
                    Button(:type => "button", :class => cls_slot1, Symbol("data-cac-slot") => "1",
                        :on_click => () -> set_cac_slot(Int32(1)), "CUSTOM 2"),
                    Button(:type => "button", :class => cls_slot2, Symbol("data-cac-slot") => "2",
                        :on_click => () -> set_cac_slot(Int32(2)), "CUSTOM 3"),
                ),
                Div(
                    :class => "mw2-frosted-band",
                    Div(
                        :class => "band-left",
                        Div(:class => "band-wname", Symbol("data-cac-weap-name") => "1", Symbol("data-cac-title") => "1", txt_weap_name),
                        Div(:class => "band-wcls", Symbol("data-cac-weap-cls") => "1", txt_weap_cls),
                        P(:class => "band-wdesc", Symbol("data-cac-weap-desc") => "1", txt_weap_desc),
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
                            Span(:class => "cac-slot-eyebrow", "SECONDARY [2 / Q]"),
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
                                Div(:class => "pk-name", Symbol("data-cac-p1-name") => "1", txt_p1_name),
                                Div(:class => "pk-desc", Symbol("data-cac-p1-desc") => "1", txt_p1_desc),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p2",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_2)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-name", Symbol("data-cac-p2-name") => "1", txt_p2_name),
                                Div(:class => "pk-desc", Symbol("data-cac-p2-desc") => "1", txt_p2_desc),
                            ),
                        ),
                        Div(
                            :class => "perk-slot p3",
                            Div(:class => "pk-icon", RawHtml(_SVG_PERK_3)),
                            Div(
                                :class => "pk-copy",
                                Div(:class => "pk-name", Symbol("data-cac-p3-name") => "1", txt_p3_name),
                                Div(:class => "pk-desc", Symbol("data-cac-p3-desc") => "1", txt_p3_desc),
                            ),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 4: OPTIONS (6 ROWS + REACTIVE DESCRIPTION CARD)
        # =====================================================================
        Div(
            :class => cls_options,
            Symbol("data-screen") => "OPTIONS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "OPTIONS"),
                Div(
                    :class => "opt-list mw2-opt-list",
                    _opt_row("sens", "LOOK SENSITIVITY", "data-opt-sens-val", txt_sens,
                        "Adjusts camera turn speed for mouse and controller stick aim. Higher values allow faster snap turns in close quarters.";
                        active=true, cls_node = cls_opt0, on_focus = () -> set_focused_opt(Int32(0))),
                    _opt_row("layout", "BUTTON LAYOUT", "data-opt-layout-val", txt_layout,
                        "Default places Crouch on B/C and Melee on R3/V. Tactical swaps them so Crouch and Dropshot sit on R3/V for faster gunfights.";
                        cls_node = cls_opt1, on_focus = () -> set_focused_opt(Int32(1))),
                    _opt_row("invert", "LOOK INVERSION", "data-opt-invert-val", txt_invert,
                        "Inverts vertical pitch look for both mouse and controller right stick.";
                        cls_node = cls_opt2, on_focus = () -> set_focused_opt(Int32(2))),
                    _opt_row("vib", "CONTROLLER VIBRATION", "data-opt-vib-val", txt_vib,
                        "Toggles dual-motor haptic feedback on supported controllers for gunfire, kills, damage, and airstrikes.";
                        cls_node = cls_opt3, on_focus = () -> set_focused_opt(Int32(3))),
                    _opt_row("vol", "MASTER VOLUME", "data-opt-vol-val", txt_vol,
                        "Controls synthesized gunfire, directional bot fire, hitmarkers, killstreaks, and menu audio cues.";
                        cls_node = cls_opt4, on_focus = () -> set_focused_opt(Int32(4))),
                    _opt_row("perf", "PERFORMANCE OVERLAY", "data-opt-perf-val", txt_perf,
                        "Displays live frame rate, GPU timing, and simulation tick timing during active gameplay.";
                        cls_node = cls_opt5, on_focus = () -> set_focused_opt(Int32(5))),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(
                        :type => "button", :class => "mw2-back-btn", Symbol("data-act") => "opt-back",
                        Span("BACK"), Span(:class => "xbox-b", "B"),
                    ),
                ),
            ),
            Div(
                :class => "mw2-opt-right",
                Div(
                    :class => "mw2-frosted-band is-compact opt-desc-card",
                    Div(:class => "opt-desc-eyebrow", "SETTING"),
                    Div(:id => "opt-desc-title", :class => "opt-note-title", Symbol("data-opt-desc-title") => "1", txt_opt_title),
                    P(:id => "opt-desc-body", :class => "opt-note-body", txt_opt_body),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 5: IN-MATCH CHOOSE CLASS + LIVE LOADOUT PREVIEW CARD
        # =====================================================================
        Div(
            :class => cls_choose,
            Symbol("data-screen") => "CHOOSE_CLASS",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "CHOOSE CLASS"),
                Div(:class => "mw2-sub-bar", Symbol("data-choose-sub") => "1", txt_map_mode),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-spawn-class") => "custom", Symbol("data-hover-cls") => "0",
                        Span(:class => "mi-txt", txt_custom_cls), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "assault", Symbol("data-hover-cls") => "1",
                        Span(:class => "mi-txt", "FIRST RECON (M4A1)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "sniper", Symbol("data-hover-cls") => "2",
                        Span(:class => "mi-txt", "OVERWATCH (INTERCEPTOR)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-spawn-class") => "smg", Symbol("data-hover-cls") => "3",
                        Span(:class => "mi-txt", "BREACHER (UMP-45)"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    _mw2_item("choose-cac", "EDIT CUSTOM CLASS"; cls = cls_choose_cac),
                ),
                Div(
                    :class => "mw2-back-row",
                    Button(:type => "button", :class => "mw2-back-btn", Symbol("data-act") => "choose-back",
                        Span("BACK"), Span(:class => "xbox-b", "B")),
                ),
            ),
            Div(
                :class => "mw2-choose-right",
                Div(
                    :class => cls_cp_tabs,
                    Button(:type => "button", :class => cls_cp_slot0, Symbol("data-cac-slot") => "0",
                        :on_click => () -> begin set_hover_class(Int32(0)); set_cac_slot(Int32(0)) end, "CUSTOM 1"),
                    Button(:type => "button", :class => cls_cp_slot1, Symbol("data-cac-slot") => "1",
                        :on_click => () -> begin set_hover_class(Int32(0)); set_cac_slot(Int32(1)) end, "CUSTOM 2"),
                    Button(:type => "button", :class => cls_cp_slot2, Symbol("data-cac-slot") => "2",
                        :on_click => () -> begin set_hover_class(Int32(0)); set_cac_slot(Int32(2)) end, "CUSTOM 3"),
                ),
                Div(
                    :class => "mw2-class-preview",
                    Div(
                        :class => "cp-header",
                        Div(
                            Div(:class => "cp-eyebrow", txt_cp_eyebrow),
                            Div(:class => "cp-title", Symbol("data-cp-title") => "1", txt_cp_title),
                        ),
                        Span(:class => "cp-role", Symbol("data-cp-role") => "1", txt_cp_role),
                    ),
                    Div(
                        :class => "cp-weapons",
                        Div(
                            :class => "cp-slot is-primary",
                            Div(:class => "cp-slot-lbl", "PRIMARY"),
                            Div(:class => "cp-slot-val", Symbol("data-cp-primary") => "1", txt_cp_primary),
                            Div(:class => "cp-slot-sub", Symbol("data-cp-primary-cls") => "1", txt_cp_primary_cls),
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
                        Div(:class => "cp-perk p1", Div(:class => "cp-perk-lbl", "PERK 1"), Div(:class => "cp-perk-name", Symbol("data-cp-p1") => "1", txt_cp_p1)),
                        Div(:class => "cp-perk p2", Div(:class => "cp-perk-lbl", "PERK 2"), Div(:class => "cp-perk-name", Symbol("data-cp-p2") => "1", txt_cp_p2)),
                        Div(:class => "cp-perk p3", Div(:class => "cp-perk-lbl", "PERK 3"), Div(:class => "cp-perk-name", Symbol("data-cp-p3") => "1", txt_cp_p3)),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 6: LIVE GAMEPLAY HUD
        # =====================================================================
        Div(
            :class => cls_hud,
            Symbol("data-snap-hud") => "1",

            # Damage Edge Vignette & Directional Hurt Arc (exact 1:1 selectors!)
            Div(:class => "hud-vignette", Symbol("data-snap-vignette") => "1"),
            Div(:class => "hud-hurt-arc", Symbol("data-snap-hurt-arc") => "1", RawHtml(_SVG_HURT_ARC)),

            # Classic 4-Tick Dynamic Crosshair (exact data-snap-crosshair + data-xh!)
            Div(
                :class => "hud-crosshair",
                Symbol("data-snap-crosshair") => "1",
                Span(:class => "xh-t", Symbol("data-xh") => "t"),
                Span(:class => "xh-b", Symbol("data-xh") => "b"),
                Span(:class => "xh-l", Symbol("data-xh") => "l"),
                Span(:class => "xh-r", Symbol("data-xh") => "r"),
            ),

            # Tapered Mil-Dot Sniper Scope Overlay + Hold Breath Prompt
            Div(
                :class => cls_scope,
                Symbol("data-snap-scope") => "1",
                Div(
                    :class => "scope-ring",
                    Div(:class => "scope-h"),
                    Div(:class => "scope-v"),
                    Div(:class => "scope-dot"),
                ),
                Div(
                    :class => cls_breath,
                    Symbol("data-scope-breath") => "1",
                    Span(Symbol("data-breath-pre") => "1", txt_breath_pre),
                    Span(:class => "breath-key", "SHIFT"),
                    Span(Symbol("data-breath-post") => "1", txt_breath_post),
                ),
            ),

            # Iconic X Hitmarker
            Div(
                :class => cls_hitm,
                Symbol("data-snap-hitmarker") => "1",
                Span(:class => "hm-1"), Span(:class => "hm-2"),
                Span(:class => "hm-3"), Span(:class => "hm-4"),
            ),

            # Authentic MW2 Metallic Splash Banner, Score Popup + XP Bonus, Class Change Notice & Callsign Slide-Down
            Div(
                :class => cls_medal,
                Symbol("data-snap-medal") => "1",
                Div(:class => "medal-title", txt_medal),
                Div(:class => "medal-sub", txt_medal_sub),
            ),
            Div(
                :class => cls_popup,
                Symbol("data-snap-popup") => "1",
                Div(:class => "popup-val", txt_popup),
                Div(:class => "popup-acc", txt_acc_tag),
            ),
            Div(:class => cls_class_notice, Symbol("data-class-notice") => "1", "CLASS CHANGE WILL TAKE EFFECT ON NEXT SPAWN"),
            Div(
                :class => cls_cs_slide,
                Symbol("data-cs-slide") => "1",
                Div(:class => "cs-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
                Div(
                    :class => "cs-body",
                    Div(:class => "cs-title", Symbol("data-cs-title") => "1", "UAV ONLINE"),
                    Div(:class => "cs-sub", Symbol("data-cs-sub") => "1", "[TF141] OPERATOR"),
                ),
            ),
            # Center-Bottom MW2 Reload / Low Ammo / No Ammo Prompt
            Div(
                :class => cls_rel_hint,
                Symbol("data-reload-hint") => "1",
                Span(txt_rel_hint),
                Span(:class => cls_rel_key, "R"),
            ),
            # Authentic MW2 KILLED BY Callsign Card + Skip-to-Respawn Prompt
            Div(
                :class => "hud-respawn",
                Symbol("data-snap-respawn") => "1",
                Div(:class => "kc-card-eyebrow", Symbol("data-kc-eye") => "1", "KILLED BY"),
                Div(
                    :class => "kc-card-row",
                    Div(:class => "kc-card-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
                    Div(
                        :class => "kc-card-info",
                        Div(:class => "kc-card-name", Symbol("data-kc-name") => "1", "[TF141] GHOST-01"),
                        Div(:class => "kc-card-meta", Symbol("data-kc-meta") => "1", "M4A1 • 18M"),
                        Div(
                            :class => "kc-hp-row",
                            Span(:class => "kc-hp-txt", Symbol("data-kc-hp-txt") => "1", "KILLER HP 100%"),
                            Div(:class => "kc-hp-track", Div(:class => "kc-hp-fill", Symbol("data-kc-hp-fill") => "1")),
                        ),
                    ),
                ),
                Div(:class => "kc-respawn-prompt", Symbol("data-kc-prompt") => "1", "RESPAWN IN 2.4s"),
            ),

            # TOP-LEFT: Framed Tactical Minimap
            Div(
                :class => "mw2-radar-wrap",
                Canvas(:class => "mw2-radar", :width => "156", :height => "156", Symbol("data-snap-radar") => "1"),
            ),

            # TOP-RIGHT: Subtle ADS Lock Pill + [H] Controls Toggle Hint + Toggleable In-Game Controls Card
            Div(
                :class => cls_ctrl_chip,
                Symbol("data-hud-ctrl-chip") => "1",
                Span(:class => cls_ads_pill, Symbol("data-hud-ads-pill") => "1",
                    Span(:class => "ads-dot"), Span("ADS"), Span(:class => "hud-keycap", "F")),
                Span(:class => "hud-ctrl-hint",
                    Span(:class => "hud-keycap", "H"), Span("CONTROLS")),
            ),
            Div(
                :class => cls_controls,
                Symbol("data-hud-controls") => "1",
                Div(
                    :class => "hc-head",
                    Span(:class => "hc-title", "CONTROLS"),
                    Span(:class => "hc-close", Span(:class => "hud-keycap", "H"), Span("HIDE")),
                ),
                Div(
                    :class => "hc-grid",
                    Div(:class => "hc-row is-featured", Span(:class => "hc-act", "Aim Down Sights"), Span(:class => "hc-key", "RMB / F")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Fire Weapon"), Span(:class => "hc-key", "LMB")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Move"), Span(:class => "hc-key", "W A S D")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Sprint / Steady"), Span(:class => "hc-key", "SHIFT")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Jump / Mantle"), Span(:class => "hc-key", "SPACE")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Crouch / Prone"), Span(:class => "hc-key", txt_bind_crouch)),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Melee / Reload"), Span(:class => "hc-key", txt_bind_melee)),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Swap Weapon"), Span(:class => "hc-key", "1 / 2 / Q / WHEEL")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Frag / Stun"), Span(:class => "hc-key", "G / E")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Killstreaks"), Span(:class => "hc-key", "4 / 5 / 6")),
                    Div(:class => "hc-row", Span(:class => "hc-act", "Scoreboard / Pause"), Span(:class => "hc-key", "TAB / ESC / P")),
                ),
            ),

            # Domination A/B/C Flag Status Pills (visible in Domination mode)
            Div(
                :class => cls_dom_flags,
                Symbol("data-dom-flags") => "1",
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "0", "A"),
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "1", "B"),
                Div(:class => "dom-flag is-neutral", Symbol("data-dom-flag") => "2", "C"),
            ),

            # Domination Capture Progress Bar (active while capturing/neutralizing A, B, or C)
            Div(
                :class => cls_dom_cap,
                Symbol("data-dom-cap-bar") => "1",
                Div(:class => "dom-cap-label", Symbol("data-dom-cap-lbl") => "1", txt_dom_cap),
                Div(:class => "dom-cap-track", Div(:class => "dom-cap-fill", Symbol("data-dom-cap-fill") => "1")),
            ),

            # Final Killcam Cinematic Letterbox Bar (GAME WINNING KILLCAM)
            Div(
                :class => cls_kc_bar,
                Symbol("data-killcam-bar") => "1",
                Div(
                    :class => "kc-top",
                    Span(:class => "kc-title", "GAME WINNING KILLCAM"),
                    Span(:class => cls_kc_badge, txt_kc_badge),
                ),
                Div(
                    :class => "kc-bottom",
                    Div(
                        :class => "kc-win-card",
                        Div(:class => "kc-win-emblem", RawHtml(_SVG_PRESTIGE_CREST)),
                        Div(
                            :class => "kc-win-meta",
                            Div(:class => "kc-win-name", Symbol("data-kc-card-name") => "1", "[TF141] OPERATOR"),
                            Div(:class => "kc-win-weap", Symbol("data-kc-card-weap") => "1", "WEAPON: M4A1"),
                        ),
                    ),
                    Div(:class => "kc-footer", Symbol("data-kc-footer") => "1", "OPERATOR [M4A1] GHOST-01"),
                    Span(:class => "kc-skip", "MATCH COMPLETE"),
                ),
            ),

            # BOTTOM-LEFT: Killfeed + Crest/Timer + Slanted Score Bars
            Div(
                :class => "mw2-bl-hud",
                Div(:class => "hud-killfeed", Symbol("data-snap-killfeed") => "1", _kf_static_rows()...),
                Div(:class => cls_hud_status, Symbol("data-hud-status") => "1", txt_hud_status),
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
                            Span(:class => "bar-num", Symbol("data-hud-my-k") => "1", hud_my_kills),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-my", Symbol("data-hud-my-bar") => "1")),
                        ),
                        Div(:class => "mw2-bar-row",
                            Span(:class => "bar-chev is-empty", " "),
                            Span(:class => "bar-num", Symbol("data-hud-en-k") => "1", hud_en_kills),
                            Div(:class => "bar-track", Div(:class => "bar-fill is-en", Symbol("data-hud-en-bar") => "1")),
                        ),
                    ),
                ),
            ),

            # BOTTOM-RIGHT: 3-Tier Killstreaks + Low-Ammo Reload Hint + Equipment + Ammo + D-Pad
            Div(
                :class => "mw2-br-hud",
                Div(
                    :class => "mw2-streak-stack",
                    Div(
                        :class => cls_uav_row,
                        Symbol("data-streak-row") => "uav",
                        RawHtml(_SVG_UAV_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-uav-pill") => "1",
                            Span(Symbol("data-uav-lbl") => "1", txt_uav_lbl), Span(:class => "hud-keycap", "4")),
                    ),
                    Div(
                        :class => cls_str_row,
                        Symbol("data-streak-row") => "strike",
                        RawHtml(_SVG_STRIKE_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-strike-pill") => "1",
                            Span(Symbol("data-strike-lbl") => "1", txt_str_lbl), Span(:class => "hud-keycap", "5")),
                    ),
                    Div(
                        :class => cls_har_row,
                        Symbol("data-streak-row") => "harrier",
                        RawHtml(_SVG_HARRIER_ICO),
                        Div(:class => "streak-pill", Symbol("data-snap-harrier-pill") => "1",
                            Span(Symbol("data-harrier-lbl") => "1", txt_har_lbl), Span(:class => "hud-keycap", "6")),
                    ),
                ),
                Div(:class => "reload-bar", Symbol("data-snap-reload-bar") => "1", Div(:class => "reload-fill", Symbol("data-snap-reload-fill") => "1")),
                Div(
                    :class => "mw2-ammo-cluster",
                    Div(
                        :class => "hud-equip-row",
                        Div(
                            :class => cls_eq_frag,
                            Symbol("data-equip-frag") => "1",
                            RawHtml(_SVG_FRAG_ICO),
                            Span(:class => "hud-equip-cnt", Symbol("data-frag-cnt") => "1", hud_frag_cnt),
                            Span(:class => "hud-keycap", "G"),
                        ),
                        Div(
                            :class => cls_eq_stun,
                            Symbol("data-equip-stun") => "1",
                            RawHtml(_SVG_STUN_ICO),
                            Span(:class => "hud-equip-cnt", Symbol("data-stun-cnt") => "1", hud_stun_cnt),
                            Span(:class => "hud-keycap", "E"),
                        ),
                    ),
                    Div(
                        :class => "mw2-ammo-left",
                        Div(:class => "mw2-ammo-top",
                            Div(:class => "ammo-ticks", Symbol("data-ammo-ticks") => "1", _ammo_static_ticks()...),
                            Span(:class => "mw2-res-num", Symbol("data-snap-res") => "1", hud_res_ammo),
                        ),
                        Div(:class => "mw2-ammo-sub",
                            Span(:class => "mw2-weap-lbl", Symbol("data-snap-weap-name") => "1", txt_hud_weap),
                            Span(:class => "mw2-stance-lbl", Symbol("data-hud-stance") => "1", txt_hud_stance),
                        ),
                    ),
                    Div(:class => "mw2-dpad-ring", RawHtml(_SVG_DPAD_CROSS)),
                ),
            ),

            # TAB / BACK Scoreboard
            Div(
                :class => cls_sb,
                Symbol("data-snap-scoreboard") => "1",
                Div(:class => "sb-title", Symbol("data-sb-title") => "1", Span(txt_map_mode), Span("  •  LIMIT "), Span(score_limit)),
                Table(
                    :class => "sb-table",
                    Thead(Tr(Th("OPERATOR"), Th(:class => "vb-num", "SCORE"), Th(:class => "vb-num", "KILLS"), Th(:class => "vb-num", "DEATHS"), Th(:class => "vb-num", "K/D"))),
                    Tbody(Symbol("data-snap-sb-body") => "1", _sb_static_rows()...),
                ),
            ),
        ),

        # =====================================================================
        # PAUSE MENU + RIGHT-SIDE MATCH INTEL & DYNAMIC TACTICAL KEYBINDS
        # =====================================================================
        Div(
            :class => cls_pause,
            Symbol("data-snap-pause") => "1",
            Div(
                :class => "mw2-left-col",
                Div(:class => "mw2-col-header", "PAUSED"),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-resume") => "1", Symbol("data-act") => "pause-resume",
                        Span(:class => "mi-txt", "RESUME GAME"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-change-class") => "1", Symbol("data-act") => "pause-class",
                        Span(:class => "mi-txt", "CHOOSE CLASS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-action") => "pause-options", Symbol("data-act") => "pause-options",
                        Span(:class => "mi-txt", "OPTIONS"), Span(:class => "mi-chev", RawHtml(_SVG_CHEV_RIGHT)), Span(:class => "mi-badge", "A")),
                    Div(:class => "mw2-hr"),
                    Button(:type => "button", :class => "mw2-item", Symbol("data-snap-menu") => "1", Symbol("data-act") => "pause-menu",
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
                            _pi_bind("Fire / Aim", "LMB / RMB · F"),
                            _pi_bind("Sprint / Steady", "SHIFT"),
                            _pi_bind("Crouch / Prone", txt_bind_crouch; key_attr="data-kb-crouch"),
                            _pi_bind("Primary / Sidearm", "1 / 2 / Q / WHEEL"),
                            _pi_bind("Frag / Stun", "G / E"),
                            _pi_bind("Melee / Reload", txt_bind_melee; key_attr="data-kb-melee"),
                            _pi_bind("Killstreaks / HUD", "4-6 / TAB / H"),
                        ),
                    ),
                ),
            ),
        ),

        # =====================================================================
        # SCREEN 7: VICTORY SCREEN + SORTED MATCH SCOREBOARD
        # =====================================================================
        Div(
            :class => cls_victory,
            Symbol("data-screen") => "VICTORY",
            Div(
                :class => "mw2-left-col",
                Div(:class => cls_victory_hdr, Symbol("data-victory-hdr") => "1", txt_victory_hdr),
                Div(:class => "mw2-sub-bar", Symbol("data-victory-sub") => "1", txt_map_mode),
                P(:class => "victory-stats", Symbol("data-snap-victory-stats") => "1", "30 KILLS"),
                Div(:class => "victory-rc-sync is-hidden", Symbol("data-rc-aar-sync") => "1", ""),
                Div(
                    :class => "mw2-menu-list",
                    Button(:type => "button", :class => "mw2-item is-active", Symbol("data-snap-redeploy") => "1", Symbol("data-act") => "victory-redeploy",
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
                        Span(:class => "vb-meta", Symbol("data-vb-meta") => "1", txt_map_mode),
                    ),
                    Table(
                        :class => "vb-table",
                        Thead(Tr(Th("OPERATOR"), Th(:class => "vb-num", "SCORE"), Th(:class => "vb-num", "KILLS"), Th(:class => "vb-num", "DEATHS"), Th(:class => "vb-num", "K/D"))),
                        Tbody(Symbol("data-victory-sb-body") => "1", _sb_static_rows()...),
                    ),
                ),
            ),
        ),
    )
end
