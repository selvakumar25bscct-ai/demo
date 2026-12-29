(() => {
  "use strict";

  // ---------------------------------------------------------------------------
  // Astronomy Catalog (RA in hours, Dec in degrees, Magnitude, Spectral color)
  // ---------------------------------------------------------------------------
  const STARS = [
    // Ursa Minor
    { id: "polaris", name: "Polaris", constellation: "Ursa Minor", ra: 2.53, dec: 89.26, mag: 2.0, color: "#fff5d6", note: "North Star marking the celestial pole." },
    { id: "kochab", name: "Kochab", constellation: "Ursa Minor", ra: 14.84, dec: 74.16, mag: 2.1, color: "#ffd2a1", note: "Bright orange guard star of the Little Dipper." },
    { id: "pherkad", name: "Pherkad", constellation: "Ursa Minor", ra: 15.35, dec: 71.83, mag: 3.0, color: "#dce8ff", note: "Companion guard star in the Little Dipper." },
    { id: "yildun", name: "Yildun", constellation: "Ursa Minor", ra: 17.54, dec: 86.59, mag: 4.3, color: "#f5f8ff", note: "Handle star near Polaris." },

    // Ursa Major (Big Dipper)
    { id: "dubhe", name: "Dubhe", constellation: "Ursa Major", ra: 11.06, dec: 61.75, mag: 1.8, color: "#ffcf96", note: "Upper pointer star aimed toward Polaris." },
    { id: "merak", name: "Merak", constellation: "Ursa Major", ra: 11.03, dec: 56.38, mag: 2.4, color: "#e5efff", note: "Lower pointer star of the Big Dipper bowl." },
    { id: "phecda", name: "Phecda", constellation: "Ursa Major", ra: 11.90, dec: 53.69, mag: 2.4, color: "#e8f1ff", note: "Bottom-left corner of the Big Dipper bowl." },
    { id: "megrez", name: "Megrez", constellation: "Ursa Major", ra: 12.26, dec: 57.03, mag: 3.3, color: "#eef4ff", note: "Joins the Big Dipper bowl to the handle." },
    { id: "alioth", name: "Alioth", constellation: "Ursa Major", ra: 12.90, dec: 55.96, mag: 1.8, color: "#edf3ff", note: "Brightest star in Ursa Major." },
    { id: "mizar", name: "Mizar", constellation: "Ursa Major", ra: 13.40, dec: 54.93, mag: 2.2, color: "#e8f0ff", note: "Famous optical double with Alcor in the handle." },
    { id: "alkaid", name: "Alkaid", constellation: "Ursa Major", ra: 13.79, dec: 49.31, mag: 1.9, color: "#bcd8ff", note: "Tip of the Big Dipper handle." },

    // Cassiopeia
    { id: "caph", name: "Caph", constellation: "Cassiopeia", ra: 0.15, dec: 59.15, mag: 2.3, color: "#fff4d9", note: "Western tip of the Cassiopeia W-shape." },
    { id: "schedar", name: "Schedar", constellation: "Cassiopeia", ra: 0.68, dec: 56.54, mag: 2.2, color: "#ffcb8e", note: "Warm golden giant in Cassiopeia." },
    { id: "gammacas", name: "Gamma Cas", constellation: "Cassiopeia", ra: 0.94, dec: 60.72, mag: 2.5, color: "#b6d4ff", note: "Center peak of Cassiopeia's W." },
    { id: "ruchbah", name: "Ruchbah", constellation: "Cassiopeia", ra: 1.43, dec: 60.24, mag: 2.7, color: "#e4efff", note: "Bright white star along the Milky Way." },
    { id: "segin", name: "Segin", constellation: "Cassiopeia", ra: 1.91, dec: 63.67, mag: 3.4, color: "#b8d5ff", note: "Eastern edge of Cassiopeia." },

    // Cygnus (Northern Cross)
    { id: "deneb", name: "Deneb", constellation: "Cygnus", ra: 20.69, dec: 45.28, mag: 1.3, color: "#dbeaff", note: "Supergiant tail of the Swan; Summer Triangle vertex." },
    { id: "sadr", name: "Sadr", constellation: "Cygnus", ra: 20.37, dec: 40.26, mag: 2.2, color: "#fff2ce", note: "Heart of the Northern Cross." },
    { id: "albireo", name: "Albireo", constellation: "Cygnus", ra: 19.51, dec: 27.96, mag: 3.1, color: "#ffd89e", note: "Head of Cygnus, famous gold-and-blue double." },
    { id: "gienahcyg", name: "Gienah", constellation: "Cygnus", ra: 20.77, dec: 33.97, mag: 2.5, color: "#ffd099", note: "Eastern wing tip of the Swan." },
    { id: "fawaris", name: "Fawaris", constellation: "Cygnus", ra: 19.75, dec: 45.13, mag: 2.9, color: "#dce8ff", note: "Western wing star of Cygnus." },

    // Lyra
    { id: "vega", name: "Vega", constellation: "Lyra", ra: 18.62, dec: 38.78, mag: 0.0, color: "#c2dcff", note: "Brilliant blue-white jewel of the Summer Triangle." },
    { id: "sheliak", name: "Sheliak", constellation: "Lyra", ra: 18.83, dec: 33.36, mag: 3.5, color: "#dbe8ff", note: "Eclipsing binary star in Lyra's parallelogram." },
    { id: "sulafat", name: "Sulafat", constellation: "Lyra", ra: 18.98, dec: 32.69, mag: 3.2, color: "#d5e4ff", note: "Corner of the Lyre near the Ring Nebula." },

    // Aquila
    { id: "altair", name: "Altair", constellation: "Aquila", ra: 19.85, dec: 8.87, mag: 0.8, color: "#e8f2ff", note: "Swiftly spinning Eagle star; Summer Triangle corner." },
    { id: "tarazed", name: "Tarazed", constellation: "Aquila", ra: 19.77, dec: 10.61, mag: 2.7, color: "#ffc985", note: "Warm orange companion just north of Altair." },
    { id: "alshain", name: "Alshain", constellation: "Aquila", ra: 19.92, dec: 6.41, mag: 3.7, color: "#fff1d1", note: "Southern wing-flank star beside Altair." },

    // Orion
    { id: "betelgeuse", name: "Betelgeuse", constellation: "Orion", ra: 5.92, dec: 7.41, mag: 0.5, color: "#ff9b6a", note: "Crimson red supergiant at Orion's shoulder." },
    { id: "bellatrix", name: "Bellatrix", constellation: "Orion", ra: 5.42, dec: 6.35, mag: 1.6, color: "#c4ddff", note: "Blue giant marking Orion's western shoulder." },
    { id: "alnitak", name: "Alnitak", constellation: "Orion", ra: 5.68, dec: -1.94, mag: 1.8, color: "#b7d6ff", note: "Eastern star of Orion's Belt." },
    { id: "alnilam", name: "Alnilam", constellation: "Orion", ra: 5.60, dec: -1.20, mag: 1.7, color: "#b8d7ff", note: "Center supergiant of Orion's Belt." },
    { id: "mintaka", name: "Mintaka", constellation: "Orion", ra: 5.53, dec: -0.30, mag: 2.2, color: "#bfd9ff", note: "Western Belt star nearly on the celestial equator." },
    { id: "saiph", name: "Saiph", constellation: "Orion", ra: 5.80, dec: -9.67, mag: 2.1, color: "#c1dbff", note: "Orion's eastern knee." },
    { id: "rigel", name: "Rigel", constellation: "Orion", ra: 5.24, dec: -8.20, mag: 0.1, color: "#b2d3ff", note: "Blazing blue supergiant at Orion's foot." },

    // Taurus
    { id: "aldebaran", name: "Aldebaran", constellation: "Taurus", ra: 4.60, dec: 16.51, mag: 0.9, color: "#ffad6e", note: "Fiery eye of the Bull in the Hyades." },
    { id: "elnath", name: "Elnath", constellation: "Taurus", ra: 5.44, dec: 28.61, mag: 1.7, color: "#c9e0ff", note: "Northern horn tip of Taurus." },
    { id: "tianguan", name: "Tianguan", constellation: "Taurus", ra: 5.63, dec: 21.14, mag: 3.0, color: "#c2dcff", note: "Southern horn tip of Taurus." },

    // Gemini
    { id: "castor", name: "Castor", constellation: "Gemini", ra: 7.58, dec: 31.89, mag: 1.6, color: "#dcebff", note: "Bright sextuple star system, northern Twin." },
    { id: "pollux", name: "Pollux", constellation: "Gemini", ra: 7.76, dec: 28.03, mag: 1.1, color: "#ffd099", note: "Warm golden giant, brighter of the Twins." },
    { id: "alhena", name: "Alhena", constellation: "Gemini", ra: 6.63, dec: 16.40, mag: 1.9, color: "#edf4ff", note: "Marks the southern foot of Gemini." },

    // Auriga
    { id: "capella", name: "Capella", constellation: "Auriga", ra: 5.28, dec: 46.00, mag: 0.1, color: "#fff0bf", note: "Golden sixth-brightest star in the night sky." },
    { id: "menkalinan", name: "Menkalinan", constellation: "Auriga", ra: 5.99, dec: 44.95, mag: 1.9, color: "#e5efff", note: "Shoulder of the Charioteer." },

    // Canis Major
    { id: "sirius", name: "Sirius", constellation: "Canis Major", ra: 6.75, dec: -16.72, mag: -1.46, color: "#c8e3ff", note: "Brightest star in Earth's entire night sky." },

    // Leo
    { id: "regulus", name: "Regulus", constellation: "Leo", ra: 10.14, dec: 11.97, mag: 1.4, color: "#cce2ff", note: "Royal heart of Leo the Lion." },
    { id: "algieba", name: "Algieba", constellation: "Leo", ra: 10.33, dec: 19.84, mag: 2.0, color: "#ffcf94", note: "Double star in Leo's sweeping sickle." },
    { id: "denebola", name: "Denebola", constellation: "Leo", ra: 11.82, dec: 14.57, mag: 2.1, color: "#e9f2ff", note: "Tail tuft of Leo." },
    { id: "zosma", name: "Zosma", constellation: "Leo", ra: 11.24, dec: 20.52, mag: 2.6, color: "#ebf3ff", note: "Marks the back of the Lion." },

    // Bootes
    { id: "arcturus", name: "Arcturus", constellation: "Bootes", ra: 14.26, dec: 19.18, mag: -0.05, color: "#ffbe7d", note: "Radiant orange giant; follow the arc from the Dipper." },
    { id: "izar", name: "Izar", constellation: "Bootes", ra: 14.75, dec: 27.07, mag: 2.4, color: "#ffd099", note: "Colorful binary star in Bootes' kite." },
    { id: "muphrid", name: "Muphrid", constellation: "Bootes", ra: 13.91, dec: 18.40, mag: 2.7, color: "#fff1cf", note: "Flanking star near Arcturus." },

    // Pegasus
    { id: "markab", name: "Markab", constellation: "Pegasus", ra: 23.08, dec: 15.21, mag: 2.5, color: "#d9e9ff", note: "Southwest corner of the Great Square." },
    { id: "scheat", name: "Scheat", constellation: "Pegasus", ra: 23.06, dec: 28.08, mag: 2.4, color: "#ffad73", note: "Northwest corner of the Great Square." },
    { id: "algenib", name: "Algenib", constellation: "Pegasus", ra: 0.22, dec: 15.18, mag: 2.8, color: "#c2dcff", note: "Southeast corner of the Great Square." },
    { id: "alpheratz", name: "Alpheratz", constellation: "Pegasus", ra: 0.14, dec: 29.09, mag: 2.1, color: "#d0e4ff", note: "Shared northeast corner of the Great Square." },

    // Scorpius
    { id: "antares", name: "Antares", constellation: "Scorpius", ra: 16.49, dec: -26.43, mag: 1.0, color: "#ff8c66", note: "Rival of Mars, glowing red heart of the Scorpion." },
    { id: "dschubba", name: "Dschubba", constellation: "Scorpius", ra: 16.01, dec: -22.62, mag: 2.3, color: "#bfd9ff", note: "Forehead of Scorpius." },

    // Perseus
    { id: "mirfak", name: "Mirfak", constellation: "Perseus", ra: 3.41, dec: 49.86, mag: 1.8, color: "#fff2cf", note: "Supergiant heart of the Perseus star cluster." },
    { id: "algol", name: "Algol", constellation: "Perseus", ra: 3.14, dec: 40.96, mag: 2.1, color: "#cfe3ff", note: "The winking Demon Star, an eclipsing binary." }
  ];

  const CONSTELLATION_LINES = [
    // Ursa Minor
    ["polaris", "yildun"], ["yildun", "kochab"], ["kochab", "pherkad"], ["pherkad", "yildun"],
    // Ursa Major
    ["dubhe", "merak"], ["merak", "phecda"], ["phecda", "megrez"], ["megrez", "dubhe"],
    ["megrez", "alioth"], ["alioth", "mizar"], ["mizar", "alkaid"],
    // Cassiopeia
    ["caph", "schedar"], ["schedar", "gammacas"], ["gammacas", "ruchbah"], ["ruchbah", "segin"],
    // Cygnus
    ["deneb", "sadr"], ["sadr", "albireo"], ["fawaris", "sadr"], ["sadr", "gienahcyg"],
    // Lyra
    ["vega", "sheliak"], ["sheliak", "sulafat"], ["sulafat", "vega"],
    // Aquila
    ["tarazed", "altair"], ["altair", "alshain"],
    // Orion
    ["betelgeuse", "bellatrix"], ["betelgeuse", "alnitak"], ["bellatrix", "mintaka"],
    ["alnitak", "alnilam"], ["alnilam", "mintaka"], ["alnitak", "saiph"],
    ["mintaka", "rigel"], ["saiph", "rigel"],
    // Taurus
    ["aldebaran", "tianguan"], ["aldebaran", "elnath"],
    // Gemini
    ["castor", "pollux"], ["pollux", "alhena"],
    // Auriga
    ["capella", "menkalinan"], ["capella", "elnath"],
    // Leo
    ["regulus", "algieba"], ["algieba", "zosma"], ["zosma", "denebola"], ["denebola", "regulus"],
    // Bootes
    ["arcturus", "muphrid"], ["arcturus", "izar"],
    // Pegasus Great Square
    ["markab", "scheat"], ["scheat", "alpheratz"], ["alpheratz", "algenib"], ["algenib", "markab"],
    // Scorpius
    ["antares", "dschubba"],
    // Perseus
    ["mirfak", "algol"]
  ];

  const STAR_MAP = Object.create(null);
  STARS.forEach((s) => {
    STAR_MAP[s.id] = s;
  });

  // Prominent targets for Star Hunt mode
  const HUNT_IDS = [
    "polaris", "dubhe", "alkaid", "schedar", "deneb", "vega", "altair",
    "betelgeuse", "rigel", "aldebaran", "pollux", "capella", "sirius",
    "regulus", "arcturus", "markab", "antares", "algol", "mirfak", "castor"
  ];

  const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  const MONTH_DAYS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const CARDINALS = [
    "N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
    "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"
  ];

  // Observer latitude (Mid-Northern Hemisphere for rich classic planisphere)
  const OBSERVER_LAT = 40;
  const DEG = Math.PI / 180;
  const RAD = 180 / Math.PI;
  const ROUND_SECONDS = 60;
  const STORAGE_KEY = "compass_planisphere_best_v1";

  // ---------------------------------------------------------------------------
  // Deterministic Background Stars
  // ---------------------------------------------------------------------------
  function createRng(seed) {
    let s = seed >>> 0;
    return () => {
      s = (s * 1664525 + 1013904223) >>> 0;
      return s / 4294967296;
    };
  }

  const rng = createRng(20261229);
  const BG_STARS = Array.from({ length: 240 }, () => ({
    ra: rng() * 24,
    dec: Math.asin(rng() * 1.45 - 0.45) * RAD,
    size: 0.6 + rng() * 1.25,
    alpha: 0.25 + rng() * 0.55,
    phase: rng() * Math.PI * 2
  }));

  // Approximate Milky Way ridge points (RA hours, Dec degrees)
  const MILKY_WAY_POINTS = [
    { ra: 0.0, dec: 60 }, { ra: 1.5, dec: 62 }, { ra: 3.2, dec: 54 },
    { ra: 4.8, dec: 38 }, { ra: 6.0, dec: 20 }, { ra: 6.8, dec: -2 },
    { ra: 7.4, dec: -22 }, { ra: 17.5, dec: -30 }, { ra: 18.6, dec: -10 },
    { ra: 19.6, dec: 18 }, { ra: 20.5, dec: 40 }, { ra: 21.8, dec: 54 },
    { ra: 23.2, dec: 60 }, { ra: 24.0, dec: 60 }
  ];

  // ---------------------------------------------------------------------------
  // Audio Synth (optional subtle feedback chimes)
  // ---------------------------------------------------------------------------
  let audioCtx = null;

  function playTone(freq, duration = 0.14, type = "sine", volume = 0.08, endFreq = null) {
    if (!state.soundOn) return;
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      if (!audioCtx) audioCtx = new Ctx();
      if (audioCtx.state === "suspended") audioCtx.resume();

      const now = audioCtx.currentTime;
      const osc = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(freq, now);
      if (endFreq !== null) {
        osc.frequency.exponentialRampToValueAtTime(Math.max(40, endFreq), now + duration);
      }
      gain.gain.setValueAtTime(0.0001, now);
      gain.gain.linearRampToValueAtTime(volume, now + 0.015);
      gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
      osc.connect(gain);
      gain.connect(audioCtx.destination);
      osc.start(now);
      osc.stop(now + duration + 0.02);
    } catch (_) {
      // Ignore audio restrictions silently
    }
  }

  function soundHit() {
    playTone(523.25, 0.16, "triangle", 0.09, 659.25);
    setTimeout(() => playTone(783.99, 0.24, "sine", 0.07, 1046.5), 75);
  }

  function soundMiss() {
    playTone(220, 0.22, "sawtooth", 0.045, 145);
  }

  function soundClick() {
    playTone(440, 0.06, "sine", 0.04, 520);
  }

  // ---------------------------------------------------------------------------
  // State & DOM Refs
  // ---------------------------------------------------------------------------
  const canvas = document.getElementById("planisphereCanvas");
  const ctx = canvas.getContext("2d");

  const dom = {
    modeBtns: Array.from(document.querySelectorAll(".mode-btn")),
    hudScore: document.getElementById("hudScore"),
    hudStreak: document.getElementById("hudStreak"),
    hudTimer: document.getElementById("hudTimer"),
    hudTimerWrap: document.getElementById("hudTimerWrap"),
    btnSound: document.getElementById("btnSound"),
    soundIcon: document.getElementById("soundIcon"),
    overlayCard: document.getElementById("overlayCard"),
    overlayBadge: document.getElementById("overlayBadge"),
    overlayTitle: document.getElementById("overlayTitle"),
    overlayDesc: document.getElementById("overlayDesc"),
    overlayMetrics: document.getElementById("overlayMetrics"),
    finalScore: document.getElementById("finalScore"),
    finalHits: document.getElementById("finalHits"),
    finalBest: document.getElementById("finalBest"),
    btnStart: document.getElementById("btnStart"),
    toast: document.getElementById("toast"),
    dragAimBtn: document.getElementById("dragAimBtn"),
    dragSkyBtn: document.getElementById("dragSkyBtn"),
    missionCard: document.getElementById("missionCard"),
    missionKicker: document.getElementById("missionKicker"),
    roundTag: document.getElementById("roundTag"),
    missionTitle: document.getElementById("missionTitle"),
    missionClue: document.getElementById("missionClue"),
    metaConst: document.getElementById("metaConst"),
    metaHint: document.getElementById("metaHint"),
    btnLock: document.getElementById("btnLock"),
    btnHint: document.getElementById("btnHint"),
    btnSkip: document.getElementById("btnSkip"),
    inspectorCard: document.getElementById("inspectorCard"),
    inspectName: document.getElementById("inspectName"),
    inspectDesc: document.getElementById("inspectDesc"),
    inspectConst: document.getElementById("inspectConst"),
    inspectMag: document.getElementById("inspectMag"),
    inspectAz: document.getElementById("inspectAz"),
    inspectAlt: document.getElementById("inspectAlt"),
    readoutCardinal: document.getElementById("readoutCardinal"),
    readoutAz: document.getElementById("readoutAz"),
    readoutAlt: document.getElementById("readoutAlt"),
    dateSlider: document.getElementById("dateSlider"),
    timeSlider: document.getElementById("timeSlider"),
    dateLabel: document.getElementById("dateLabel"),
    timeLabel: document.getElementById("timeLabel"),
    lstLabel: document.getElementById("lstLabel"),
    btnNow: document.getElementById("btnNow"),
    toggleLines: document.getElementById("toggleLines"),
    toggleLabels: document.getElementById("toggleLabels"),
    toggleGrid: document.getElementById("toggleGrid"),
    toggleMilky: document.getElementById("toggleMilky")
  };

  function loadBest() {
    try {
      return Number(localStorage.getItem(STORAGE_KEY) || 0) || 0;
    } catch (_) {
      return 0;
    }
  }

  function saveBest(val) {
    try {
      localStorage.setItem(STORAGE_KEY, String(val));
    } catch (_) {
      // Ignore storage errors
    }
  }

  const state = {
    mode: "hunt", // "hunt" | "bearing" | "explore"
    playing: false,
    score: 0,
    best: loadBest(),
    streak: 0,
    hits: 0,
    round: 1,
    timeLeft: ROUND_SECONDS,
    dayOfYear: 362, // Dec 29
    minutesOfDay: 21 * 60, // 21:00
    aimAz: 0, // degrees [0, 360)
    aimAlt: 45, // degrees [0, 90]
    dragPref: "aim", // fallback / explicit mode for touch
    dragActive: null, // null | "aim" | "sky"
    lastRingAngle: 0,
    target: null, // { type: "star"|"bearing", star?, az, alt, label, clue }
    hintShown: false,
    selectedStarId: "polaris",
    hoveredStarId: null,
    soundOn: true,
    showLines: true,
    showLabels: true,
    showGrid: true,
    showMilky: true,
    pulseEffects: [], // { az, alt, color, age, maxAge }
    lastFeedbackLine: null, // { fromAz, fromAlt, toAz, toAlt, age, maxAge, hit }
    floatingTexts: [], // { x, y, text, color, age, maxAge }
    keys: new Set(),
    toastTimer: null,
    geom: { cx: 380, cy: 380, skyR: 295, outerR: 356, size: 760 }
  };

  // ---------------------------------------------------------------------------
  // Coordinate Math (Equatorial RA/Dec -> Horizontal Az/Alt -> Planisphere XY)
  // ---------------------------------------------------------------------------
  function normalizeDeg(d) {
    return ((d % 360) + 360) % 360;
  }

  function getLSTHours() {
    // Approximate Local Sidereal Time from dayOfYear (0..364) and local minutes
    // Vernal equinox ~ day 80 (Mar 21), LST ~ 0h at midnight on Sept 22 (~day 265)
    const hours = state.minutesOfDay / 60;
    const daysSinceJ2000 = state.dayOfYear - 80;
    const lst = (hours + 12 + (daysSinceJ2000 * 24) / 365.2422) % 24;
    return (lst + 24) % 24;
  }

  function equatorialToHorizontal(raHours, decDeg, lstHours) {
    const ha = (lstHours - raHours) * 15 * DEG;
    const dec = decDeg * DEG;
    const lat = OBSERVER_LAT * DEG;

    const sinAlt = Math.sin(dec) * Math.sin(lat) + Math.cos(dec) * Math.cos(lat) * Math.cos(ha);
    const clampedSinAlt = Math.max(-1, Math.min(1, sinAlt));
    const alt = Math.asin(clampedSinAlt);

    const cosAlt = Math.cos(alt);
    let az = 0;
    if (cosAlt > 1e-6) {
      const cosAz = (Math.sin(dec) - Math.sin(alt) * Math.sin(lat)) / (cosAlt * Math.cos(lat));
      const sinAz = (-Math.cos(dec) * Math.sin(ha)) / cosAlt;
      az = Math.atan2(sinAz, Math.max(-1, Math.min(1, cosAz))) * RAD;
    }
    return {
      az: normalizeDeg(az),
      alt: alt * RAD
    };
  }

  function azAltToXY(azDeg, altDeg) {
    const { cx, cy, skyR } = state.geom;
    const clampedAlt = Math.max(0, Math.min(90, altDeg));
    const r = ((90 - clampedAlt) / 90) * skyR;
    // North = top (0°), East = right (90°), South = bottom (180°), West = left (270°)
    const theta = (azDeg - 90) * DEG;
    return {
      x: cx + r * Math.cos(theta),
      y: cy + r * Math.sin(theta)
    };
  }

  function xyToAzAlt(x, y) {
    const { cx, cy, skyR } = state.geom;
    const dx = x - cx;
    const dy = y - cy;
    const r = Math.hypot(dx, dy);
    const theta = Math.atan2(dy, dx) * RAD;
    const az = normalizeDeg(theta + 90);
    const alt = Math.max(0, Math.min(90, 90 - (Math.min(r, skyR) / skyR) * 90));
    return { az, alt, r };
  }

  function angularSeparation(az1, alt1, az2, alt2) {
    const a1 = alt1 * DEG;
    const a2 = alt2 * DEG;
    const dAz = (az2 - az1) * DEG;
    const cosD = Math.sin(a1) * Math.sin(a2) + Math.cos(a1) * Math.cos(a2) * Math.cos(dAz);
    return Math.acos(Math.max(-1, Math.min(1, cosD))) * RAD;
  }

  function azToCardinal(az) {
    const idx = Math.round(normalizeDeg(az) / 22.5) % 16;
    return CARDINALS[idx];
  }

  function formatDayOfYear(dayIdx) {
    let rem = Math.max(0, Math.min(364, Math.floor(dayIdx)));
    for (let m = 0; m < 12; m++) {
      if (rem < MONTH_DAYS[m]) {
        return `${MONTHS[m]} ${rem + 1}`;
      }
      rem -= MONTH_DAYS[m];
    }
    return "Dec 31";
  }

  function formatTime(totalMinutes) {
    const mins = ((Math.round(totalMinutes) % 1440) + 1440) % 1440;
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    return `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
  }

  // ---------------------------------------------------------------------------
  // UI Helpers
  // ---------------------------------------------------------------------------
  function showToast(msg, kind = "info") {
    dom.toast.textContent = msg;
    dom.toast.className = `toast show ${kind}`;
    clearTimeout(state.toastTimer);
    state.toastTimer = setTimeout(() => {
      dom.toast.classList.remove("show");
    }, 2200);
  }

  function updateReadouts() {
    const azRounded = Math.round(normalizeDeg(state.aimAz)) % 360;
    const altRounded = Math.round(state.aimAlt);
    dom.readoutAz.textContent = `${String(azRounded).padStart(3, "0")}°`;
    dom.readoutAlt.textContent = `${altRounded}°`;
    dom.readoutCardinal.textContent = azToCardinal(azRounded);

    dom.dateLabel.textContent = formatDayOfYear(state.dayOfYear);
    dom.timeLabel.textContent = formatTime(state.minutesOfDay);
    dom.dateSlider.value = String(Math.round(state.dayOfYear));
    dom.timeSlider.value = String(Math.round(state.minutesOfDay));
    dom.lstLabel.textContent = `${getLSTHours().toFixed(1)}h`;

    dom.hudScore.textContent = String(state.score);
    dom.hudStreak.textContent = String(state.streak);
    const secs = Math.max(0, Math.ceil(state.timeLeft));
    dom.hudTimer.textContent = `${secs}s`;
    dom.hudTimer.classList.toggle("warn", state.playing && state.mode !== "explore" && secs <= 12);
  }

  function updateInspector(starId) {
    const star = STAR_MAP[starId];
    if (!star) return;
    const pos = equatorialToHorizontal(star.ra, star.dec, getLSTHours());
    dom.inspectName.textContent = star.name;
    dom.inspectDesc.textContent = star.note;
    dom.inspectConst.textContent = star.constellation;
    dom.inspectMag.textContent = star.mag.toFixed(1);
    dom.inspectAz.textContent = `${Math.round(pos.az)}° ${azToCardinal(pos.az)}`;
    dom.inspectAlt.textContent = pos.alt >= 0 ? `${Math.round(pos.alt)}°` : "Below horizon";
  }

  function setMode(mode) {
    if (state.mode === mode) return;
    state.mode = mode;
    state.playing = false;
    state.target = null;
    state.hintShown = false;
    state.lastFeedbackLine = null;
    soundClick();

    dom.modeBtns.forEach((btn) => {
      const active = btn.dataset.mode === mode;
      btn.classList.toggle("active", active);
      btn.setAttribute("aria-selected", String(active));
    });

    if (mode === "explore") {
      dom.overlayCard.classList.add("hidden");
      dom.missionCard.hidden = true;
      dom.inspectorCard.hidden = false;
      dom.hudTimerWrap.style.opacity = "0.4";
      updateInspector(state.selectedStarId);
      showToast("Explore Mode — Drag sky or spin the date wheel", "info");
    } else {
      dom.missionCard.hidden = false;
      dom.inspectorCard.hidden = true;
      dom.hudTimerWrap.style.opacity = "1";
      dom.btnLock.disabled = true;
      dom.btnHint.disabled = true;
      dom.btnSkip.disabled = true;
      dom.overlayMetrics.hidden = true;
      dom.overlayCard.classList.remove("hidden");
      if (mode === "hunt") {
        dom.overlayBadge.textContent = "STAR HUNT";
        dom.overlayTitle.textContent = "Chart the Brightest Stars";
        dom.overlayDesc.innerHTML = "Locate each target star on the planisphere. Spin the <strong>Sky Wheel</strong> if it hasn't risen yet, aim the brass sight, and lock your bearing.";
        dom.btnStart.textContent = "Start Star Hunt";
      } else {
        dom.overlayBadge.textContent = "BEARING MATCH";
        dom.overlayTitle.textContent = "True Compass Navigation";
        dom.overlayDesc.innerHTML = "Given a celestial <strong>azimuth bearing</strong> and <strong>altitude</strong>, sweep the brass compass needle precisely onto the coordinates.";
        dom.btnStart.textContent = "Start Bearing Match";
      }
      dom.missionTitle.textContent = "Ready to Chart";
      dom.missionClue.textContent = "Press Start to receive your first navigation fix.";
      dom.metaConst.textContent = "—";
      dom.metaHint.textContent = "—";
    }
    updateReadouts();
  }

  function startGame() {
    soundClick();
    state.playing = true;
    state.score = 0;
    state.streak = 0;
    state.hits = 0;
    state.round = 1;
    state.timeLeft = ROUND_SECONDS;
    state.hintShown = false;
    state.lastFeedbackLine = null;
    state.pulseEffects = [];
    state.floatingTexts = [];

    dom.overlayCard.classList.add("hidden");
    dom.btnLock.disabled = false;
    dom.btnHint.disabled = false;
    dom.btnSkip.disabled = false;

    nextTarget();
    updateReadouts();
    canvas.focus({ preventScroll: true });
  }

  function endGame() {
    state.playing = false;
    if (state.score > state.best) {
      state.best = state.score;
      saveBest(state.best);
    }
    dom.btnLock.disabled = true;
    dom.btnHint.disabled = true;
    dom.btnSkip.disabled = true;

    dom.overlayBadge.textContent = "VOYAGE COMPLETE";
    dom.overlayTitle.textContent = state.hits >= 6 ? "Master Navigator!" : "Good Celestial Fix";
    dom.overlayDesc.textContent = "Your compass log is complete. Play again to sharpen your bearing speed and streak.";
    dom.finalScore.textContent = String(state.score);
    dom.finalHits.textContent = String(state.hits);
    dom.finalBest.textContent = String(state.best);
    dom.overlayMetrics.hidden = false;
    dom.btnStart.textContent = "Play Again";
    dom.overlayCard.classList.remove("hidden");
    updateReadouts();
  }

  function getVisibleHuntStars() {
    const lst = getLSTHours();
    return HUNT_IDS
      .map((id) => ({ star: STAR_MAP[id], pos: equatorialToHorizontal(STAR_MAP[id].ra, STAR_MAP[id].dec, lst) }))
      .filter((entry) => entry.star && entry.pos.alt >= 10);
  }

  function nextTarget() {
    state.hintShown = false;
    dom.roundTag.textContent = `Round ${state.round}`;

    if (state.mode === "hunt") {
      dom.missionKicker.textContent = "STAR HUNT TARGET";
      let candidates = getVisibleHuntStars();
      if (state.target && state.target.star && candidates.length > 1) {
        candidates = candidates.filter((c) => c.star.id !== state.target.star.id);
      }
      if (candidates.length === 0) {
        // Fallback: rotate time slightly to bring stars above horizon
        state.minutesOfDay = (state.minutesOfDay + 240) % 1440;
        candidates = getVisibleHuntStars();
      }
      const chosen = candidates[Math.floor(Math.random() * candidates.length)] || { star: STAR_MAP.polaris, pos: { az: 0, alt: OBSERVER_LAT } };
      state.target = {
        type: "star",
        star: chosen.star,
        az: chosen.pos.az,
        alt: chosen.pos.alt
      };
      dom.missionTitle.textContent = `Locate ${chosen.star.name}`;
      dom.missionClue.textContent = chosen.star.note;
      dom.metaConst.textContent = chosen.star.constellation;
      dom.metaHint.textContent = "Hidden (use Hint)";
    } else {
      dom.missionKicker.textContent = "COMPASS BEARING";
      const az = Math.floor(Math.random() * 72) * 5; // multiples of 5°
      const alt = 15 + Math.floor(Math.random() * 13) * 5; // 15°..75°
      const card = azToCardinal(az);
      state.target = {
        type: "bearing",
        az,
        alt
      };
      dom.missionTitle.textContent = `${String(az).padStart(3, "0")}° ${card} · Alt ${alt}°`;
      dom.missionClue.textContent = "Sweep the brass compass reticle to match this azimuth and altitude on the horizon dial.";
      dom.metaConst.textContent = "Grid Fix";
      dom.metaHint.textContent = `${card} quadrant`;
    }
  }

  function revealHint() {
    if (!state.playing || !state.target) return;
    state.hintShown = true;
    soundClick();
    if (state.target.type === "star") {
      const pos = equatorialToHorizontal(state.target.star.ra, state.target.star.dec, getLSTHours());
      state.target.az = pos.az;
      state.target.alt = pos.alt;
      if (pos.alt < 0) {
        dom.metaHint.textContent = "Below horizon — spin wheel!";
        showToast("Target is below horizon — rotate the Sky Wheel!", "info");
      } else {
        dom.metaHint.textContent = `${Math.round(pos.az)}° ${azToCardinal(pos.az)} · ${Math.round(pos.alt)}°`;
        showToast(`Hint: ${azToCardinal(pos.az)} around ${Math.round(pos.alt)}° altitude`, "info");
      }
    } else {
      state.pulseEffects.push({
        az: state.target.az,
        alt: state.target.alt,
        color: "#67d4f5",
        age: 0,
        maxAge: 1.4
      });
      showToast("Target ring illuminated on compass", "info");
    }
  }

  function lockBearing() {
    if (!state.playing || !state.target) return;
    const lst = getLSTHours();
    let targetAz = state.target.az;
    let targetAlt = state.target.alt;
    let label = "Fix";

    if (state.target.type === "star") {
      const pos = equatorialToHorizontal(state.target.star.ra, state.target.star.dec, lst);
      targetAz = pos.az;
      targetAlt = pos.alt;
      label = state.target.star.name;
      if (targetAlt < 0) {
        showToast(`${label} is below the horizon! Spin the sky wheel first.`, "bad");
        soundMiss();
        return;
      }
    }

    const errDeg = angularSeparation(state.aimAz, state.aimAlt, targetAz, targetAlt);
    const threshold = state.mode === "hunt" ? 13 : 10;
    const hitXY = azAltToXY(targetAz, targetAlt);

    state.lastFeedbackLine = {
      fromAz: state.aimAz,
      fromAlt: state.aimAlt,
      toAz: targetAz,
      toAlt: targetAlt,
      age: 0,
      maxAge: 1.6,
      hit: errDeg <= threshold
    };

    if (errDeg <= threshold) {
      soundHit();
      state.streak += 1;
      state.hits += 1;
      const accuracyBonus = Math.round((1 - errDeg / (threshold + 4)) * 180);
      const streakBonus = Math.min(state.streak - 1, 5) * 35;
      const hintPenalty = state.hintShown ? 40 : 0;
      const gained = Math.max(50, 100 + accuracyBonus + streakBonus - hintPenalty);
      state.score += gained;
      state.timeLeft = Math.min(90, state.timeLeft + 4);

      state.pulseEffects.push({
        az: targetAz,
        alt: targetAlt,
        color: "#58e09d",
        age: 0,
        maxAge: 1.0
      });
      state.floatingTexts.push({
        x: hitXY.x,
        y: hitXY.y - 16,
        text: `+${gained} (${errDeg.toFixed(1)}°)`,
        color: "#58e09d",
        age: 0,
        maxAge: 1.3
      });
      showToast(`Direct fix! ${errDeg.toFixed(1)}° error · +4s bonus`, "good");
      state.round += 1;
      nextTarget();
    } else {
      soundMiss();
      state.streak = 0;
      state.pulseEffects.push({
        az: state.aimAz,
        alt: state.aimAlt,
        color: "#f27474",
        age: 0,
        maxAge: 0.75
      });
      state.floatingTexts.push({
        x: hitXY.x,
        y: hitXY.y - 14,
        text: `${errDeg.toFixed(1)}° off`,
        color: "#f27474",
        age: 0,
        maxAge: 1.1
      });
      showToast(`Off by ${errDeg.toFixed(1)}° — adjust your bearing!`, "bad");
    }

    updateReadouts();
  }

  function skipTarget() {
    if (!state.playing) return;
    soundClick();
    state.streak = 0;
    state.timeLeft = Math.max(0, state.timeLeft - 4);
    state.round += 1;
    showToast("Skipped (-4s)", "info");
    nextTarget();
    updateReadouts();
  }

  // ---------------------------------------------------------------------------
  // Canvas Sizing & Pointer Interaction
  // ---------------------------------------------------------------------------
  function resizeCanvas() {
    const rect = canvas.parentElement.getBoundingClientRect();
    const cssSize = Math.max(280, Math.floor(Math.min(rect.width, rect.height)));
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.floor(cssSize * dpr);
    canvas.height = Math.floor(cssSize * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

    const cx = cssSize / 2;
    const cy = cssSize / 2;
    const outerR = cssSize * 0.468;
    const skyR = cssSize * 0.378;
    state.geom = { cx, cy, skyR, outerR, size: cssSize };
  }

  function getCanvasCoords(evt) {
    const rect = canvas.getBoundingClientRect();
    return {
      x: evt.clientX - rect.left,
      y: evt.clientY - rect.top
    };
  }

  function pickStarNear(x, y, maxDist = 20) {
    const lst = getLSTHours();
    let bestId = null;
    let bestDist = maxDist;
    for (const s of STARS) {
      const pos = equatorialToHorizontal(s.ra, s.dec, lst);
      if (pos.alt < 0) continue;
      const p = azAltToXY(pos.az, pos.alt);
      const d = Math.hypot(x - p.x, y - p.y);
      if (d < bestDist) {
        bestDist = d;
        bestId = s.id;
      }
    }
    return bestId;
  }

  canvas.addEventListener("pointerdown", (evt) => {
    const { x, y } = getCanvasCoords(evt);
    const { cx, cy, skyR, outerR } = state.geom;
    const dist = Math.hypot(x - cx, y - cy);

    canvas.setPointerCapture(evt.pointerId);

    const onOuterRing = dist >= skyR + 4 && dist <= outerR + 18;
    if (onOuterRing || state.dragPref === "sky") {
      state.dragActive = "sky";
      state.lastRingAngle = Math.atan2(y - cy, x - cx);
    } else {
      state.dragActive = "aim";
      const { az, alt } = xyToAzAlt(x, y);
      state.aimAz = az;
      state.aimAlt = alt;

      const starId = pickStarNear(x, y, 22);
      if (starId) {
        state.selectedStarId = starId;
        if (state.mode === "explore") {
          updateInspector(starId);
          soundClick();
        }
      }
      updateReadouts();
    }
  });

  canvas.addEventListener("pointermove", (evt) => {
    const { x, y } = getCanvasCoords(evt);
    const { cx, cy } = state.geom;

    if (state.dragActive === "sky") {
      const angle = Math.atan2(y - cy, x - cx);
      let delta = angle - state.lastRingAngle;
      if (delta > Math.PI) delta -= Math.PI * 2;
      if (delta < -Math.PI) delta += Math.PI * 2;
      state.lastRingAngle = angle;

      // Rotate sky wheel smoothly (~24 hours per full revolution)
      const deltaMinutes = (delta / (Math.PI * 2)) * 1440;
      state.minutesOfDay = ((state.minutesOfDay + deltaMinutes) % 1440 + 1440) % 1440;
      if (state.mode === "explore") updateInspector(state.selectedStarId);
      updateReadouts();
      return;
    }

    if (state.dragActive === "aim") {
      const { az, alt } = xyToAzAlt(x, y);
      state.aimAz = az;
      state.aimAlt = alt;
      updateReadouts();
      return;
    }

    // Hover feedback
    const hovered = pickStarNear(x, y, 18);
    state.hoveredStarId = hovered;
    if (hovered && state.mode === "explore") {
      updateInspector(hovered);
    }
  });

  canvas.addEventListener("pointerup", (evt) => {
    if (canvas.hasPointerCapture(evt.pointerId)) {
      canvas.releasePointerCapture(evt.pointerId);
    }
    state.dragActive = null;
  });

  canvas.addEventListener("pointercancel", () => {
    state.dragActive = null;
  });

  canvas.addEventListener("dblclick", () => {
    if (state.playing) lockBearing();
  });

  // Keyboard Controls
  window.addEventListener("keydown", (evt) => {
    const tag = evt.target && evt.target.tagName;
    if (tag === "INPUT" || tag === "TEXTAREA") return;

    const key = evt.key.toLowerCase();
    if (["arrowleft", "arrowright", "arrowup", "arrowdown", " ", "enter"].includes(key)) {
      if (document.activeElement === canvas || state.playing) {
        evt.preventDefault();
      }
    }
    if ((key === " " || key === "enter") && state.playing) {
      lockBearing();
      return;
    }
    if (key === "h" && state.playing) {
      revealHint();
      return;
    }
    state.keys.add(key);
  });

  window.addEventListener("keyup", (evt) => {
    state.keys.delete(evt.key.toLowerCase());
  });

  // ---------------------------------------------------------------------------
  // Control Wiring
  // ---------------------------------------------------------------------------
  dom.modeBtns.forEach((btn) => {
    btn.addEventListener("click", () => setMode(btn.dataset.mode));
  });

  dom.btnStart.addEventListener("click", startGame);
  dom.btnLock.addEventListener("click", lockBearing);
  dom.btnHint.addEventListener("click", revealHint);
  dom.btnSkip.addEventListener("click", skipTarget);

  dom.btnSound.addEventListener("click", () => {
    state.soundOn = !state.soundOn;
    dom.soundIcon.textContent = state.soundOn ? "🔊" : "🔇";
    dom.btnSound.setAttribute("aria-pressed", String(state.soundOn));
  });

  dom.dragAimBtn.addEventListener("click", () => {
    state.dragPref = "aim";
    dom.dragAimBtn.classList.add("active");
    dom.dragSkyBtn.classList.remove("active");
  });

  dom.dragSkyBtn.addEventListener("click", () => {
    state.dragPref = "sky";
    dom.dragSkyBtn.classList.add("active");
    dom.dragAimBtn.classList.remove("active");
  });

  dom.dateSlider.addEventListener("input", () => {
    state.dayOfYear = Number(dom.dateSlider.value);
    if (state.mode === "explore") updateInspector(state.selectedStarId);
    updateReadouts();
  });

  dom.timeSlider.addEventListener("input", () => {
    state.minutesOfDay = Number(dom.timeSlider.value);
    if (state.mode === "explore") updateInspector(state.selectedStarId);
    updateReadouts();
  });

  dom.btnNow.addEventListener("click", () => {
    const now = new Date();
    const start = new Date(now.getFullYear(), 0, 0);
    const diff = now - start;
    state.dayOfYear = Math.max(0, Math.min(364, Math.floor(diff / 86400000) - 1));
    state.minutesOfDay = now.getHours() * 60 + now.getMinutes();
    soundClick();
    if (state.mode === "explore") updateInspector(state.selectedStarId);
    updateReadouts();
    showToast("Sky Wheel synced to current local time", "info");
  });

  dom.toggleLines.addEventListener("change", () => { state.showLines = dom.toggleLines.checked; });
  dom.toggleLabels.addEventListener("change", () => { state.showLabels = dom.toggleLabels.checked; });
  dom.toggleGrid.addEventListener("change", () => { state.showGrid = dom.toggleGrid.checked; });
  dom.toggleMilky.addEventListener("change", () => { state.showMilky = dom.toggleMilky.checked; });

  window.addEventListener("resize", resizeCanvas);

  // ---------------------------------------------------------------------------
  // Rendering
  // ---------------------------------------------------------------------------
  function drawBrassRing(lst) {
    const { cx, cy, skyR, outerR } = state.geom;

    // Outer antique brass bezel
    const bezelGrad = ctx.createRadialGradient(cx, cy, skyR, cx, cy, outerR);
    bezelGrad.addColorStop(0, "#241d11");
    bezelGrad.addColorStop(0.25, "#5c4623");
    bezelGrad.addColorStop(0.55, "#b38a45");
    bezelGrad.addColorStop(0.82, "#755829");
    bezelGrad.addColorStop(1, "#2f2312");

    ctx.beginPath();
    ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
    ctx.arc(cx, cy, skyR, 0, Math.PI * 2, true);
    ctx.fillStyle = bezelGrad;
    ctx.fill();

    // Fine rim strokes
    ctx.strokeStyle = "rgba(255, 232, 179, 0.55)";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.arc(cx, cy, outerR - 1, 0, Math.PI * 2);
    ctx.stroke();

    ctx.strokeStyle = "rgba(255, 224, 155, 0.65)";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(cx, cy, skyR + 1, 0, Math.PI * 2);
    ctx.stroke();

    // Rotating outer Month markers (indicates spinning Sky Wheel)
    const monthRingR = (skyR + outerR) * 0.56;
    const lstOffsetRad = (lst / 24) * Math.PI * 2;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.font = `600 ${Math.max(9, Math.round(state.geom.size * 0.0145))}px "Segoe UI", sans-serif`;
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    for (let m = 0; m < 12; m++) {
      const ang = (m / 12) * Math.PI * 2 - lstOffsetRad - Math.PI / 2;
      const mx = Math.cos(ang) * monthRingR;
      const my = Math.sin(ang) * monthRingR;
      ctx.save();
      ctx.translate(mx, my);
      ctx.rotate(ang + Math.PI / 2);
      ctx.fillStyle = "rgba(255, 240, 200, 0.85)";
      ctx.fillText(MONTHS[m].toUpperCase(), 0, 0);
      ctx.restore();
    }
    ctx.restore();

    // Azimuth degree ticks on inner rim of compass
    for (let deg = 0; deg < 360; deg += 5) {
      const rad = (deg - 90) * DEG;
      const isMajor = deg % 45 === 0;
      const isMid = deg % 15 === 0;
      const len = isMajor ? 13 : isMid ? 8 : 4.5;
      const r1 = skyR + 2;
      const r2 = r1 + len;

      ctx.strokeStyle = isMajor ? "#fff0c2" : isMid ? "rgba(255, 232, 180, 0.72)" : "rgba(255, 232, 180, 0.36)";
      ctx.lineWidth = isMajor ? 2 : 1;
      ctx.beginPath();
      ctx.moveTo(cx + Math.cos(rad) * r1, cy + Math.sin(rad) * r1);
      ctx.lineTo(cx + Math.cos(rad) * r2, cy + Math.sin(rad) * r2);
      ctx.stroke();
    }

    // Fixed Cardinal Labels (N, NE, E, SE, S, SW, W, NW)
    const cardinals = [
      { label: "N", deg: 0, main: true },
      { label: "NE", deg: 45, main: false },
      { label: "E", deg: 90, main: true },
      { label: "SE", deg: 135, main: false },
      { label: "S", deg: 180, main: true },
      { label: "SW", deg: 225, main: false },
      { label: "W", deg: 270, main: true },
      { label: "NW", deg: 315, main: false }
    ];

    const labelR = outerR - (outerR - skyR) * 0.16;
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    for (const c of cardinals) {
      const rad = (c.deg - 90) * DEG;
      const lx = cx + Math.cos(rad) * labelR;
      const ly = cy + Math.sin(rad) * labelR;

      ctx.beginPath();
      ctx.arc(lx, ly, c.main ? 14 : 11, 0, Math.PI * 2);
      ctx.fillStyle = c.label === "N" ? "#9d2f2f" : "#151d30";
      ctx.fill();
      ctx.strokeStyle = "#f2d189";
      ctx.lineWidth = 1.2;
      ctx.stroke();

      ctx.font = `700 ${c.main ? 12 : 9.5}px Georgia, serif`;
      ctx.fillStyle = c.label === "N" ? "#fff4dc" : "#f2d189";
      ctx.fillText(c.label, lx, ly + 0.5);
    }
  }

  function drawSkyDome(lst, timeSec) {
    const { cx, cy, skyR } = state.geom;

    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, skyR, 0, Math.PI * 2);
    ctx.clip();

    // Deep night sky radial gradient
    const skyGrad = ctx.createRadialGradient(cx, cy, 0, cx, cy, skyR);
    skyGrad.addColorStop(0, "#102347");
    skyGrad.addColorStop(0.55, "#09152d");
    skyGrad.addColorStop(1, "#050b18");
    ctx.fillStyle = skyGrad;
    ctx.fillRect(cx - skyR, cy - skyR, skyR * 2, skyR * 2);

    // Optional Milky Way band
    if (state.showMilky) {
      ctx.save();
      ctx.lineCap = "round";
      ctx.lineJoin = "round";
      const pts = MILKY_WAY_POINTS.map((p) => {
        const h = equatorialToHorizontal(p.ra, p.dec, lst);
        return { alt: h.alt, xy: azAltToXY(h.az, Math.max(-5, h.alt)) };
      });
      for (let i = 0; i < pts.length - 1; i++) {
        if (pts[i].alt < -4 && pts[i + 1].alt < -4) continue;
        ctx.strokeStyle = "rgba(145, 185, 255, 0.055)";
        ctx.lineWidth = skyR * 0.24;
        ctx.beginPath();
        ctx.moveTo(pts[i].xy.x, pts[i].xy.y);
        ctx.lineTo(pts[i + 1].xy.x, pts[i + 1].xy.y);
        ctx.stroke();

        ctx.strokeStyle = "rgba(195, 218, 255, 0.045)";
        ctx.lineWidth = skyR * 0.11;
        ctx.beginPath();
        ctx.moveTo(pts[i].xy.x, pts[i].xy.y);
        ctx.lineTo(pts[i + 1].xy.x, pts[i + 1].xy.y);
        ctx.stroke();
      }
      ctx.restore();
    }

    // Altitude Circles & Cardinal Crosshairs
    if (state.showGrid) {
      ctx.strokeStyle = "rgba(217, 174, 98, 0.16)";
      ctx.lineWidth = 1;
      for (const alt of [30, 60]) {
        const r = ((90 - alt) / 90) * skyR;
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, Math.PI * 2);
        ctx.stroke();

        ctx.fillStyle = "rgba(217, 174, 98, 0.45)";
        ctx.font = `10px "Segoe UI", sans-serif`;
        ctx.textAlign = "left";
        ctx.textBaseline = "bottom";
        ctx.fillText(`${alt}°`, cx + 4, cy - r - 2);
      }

      ctx.strokeStyle = "rgba(217, 174, 98, 0.12)";
      ctx.beginPath();
      ctx.moveTo(cx - skyR, cy);
      ctx.lineTo(cx + skyR, cy);
      ctx.moveTo(cx, cy - skyR);
      ctx.lineTo(cx, cy + skyR);
      ctx.stroke();
    }

    // Background twinkle stars
    for (const bs of BG_STARS) {
      const h = equatorialToHorizontal(bs.ra, bs.dec, lst);
      if (h.alt <= 0.5) continue;
      const p = azAltToXY(h.az, h.alt);
      const twinkle = 0.72 + 0.28 * Math.sin(timeSec * 1.9 + bs.phase);
      ctx.fillStyle = `rgba(215, 232, 255, ${(bs.alpha * twinkle).toFixed(3)})`;
      ctx.beginPath();
      ctx.arc(p.x, p.y, bs.size, 0, Math.PI * 2);
      ctx.fill();
    }

    // Precompute catalog positions
    const projected = Object.create(null);
    for (const s of STARS) {
      const h = equatorialToHorizontal(s.ra, s.dec, lst);
      projected[s.id] = {
        az: h.az,
        alt: h.alt,
        xy: azAltToXY(h.az, h.alt)
      };
    }

    // Constellation lines
    if (state.showLines) {
      ctx.lineWidth = 1.25;
      for (const [aId, bId] of CONSTELLATION_LINES) {
        const a = projected[aId];
        const b = projected[bId];
        if (!a || !b || a.alt < 0 || b.alt < 0) continue;

        const isTargetConst =
          state.playing &&
          state.hintShown &&
          state.target &&
          state.target.type === "star" &&
          STAR_MAP[aId].constellation === state.target.star.constellation;

        ctx.strokeStyle = isTargetConst
          ? "rgba(103, 212, 245, 0.78)"
          : "rgba(148, 192, 255, 0.34)";
        ctx.beginPath();
        ctx.moveTo(a.xy.x, a.xy.y);
        ctx.lineTo(b.xy.x, b.xy.y);
        ctx.stroke();
      }
    }

    // Catalog stars
    for (const s of STARS) {
      const p = projected[s.id];
      if (!p || p.alt < 0) continue;

      const radius = Math.max(2.0, Math.min(5.8, 4.4 - s.mag * 0.78));
      const isSelected = state.mode === "explore" && (s.id === state.selectedStarId || s.id === state.hoveredStarId);

      // Soft star glow
      const glow = ctx.createRadialGradient(p.xy.x, p.xy.y, 0, p.xy.x, p.xy.y, radius * 3.1);
      glow.addColorStop(0, s.color);
      glow.addColorStop(0.35, "rgba(255, 255, 255, 0.25)");
      glow.addColorStop(1, "rgba(255, 255, 255, 0)");
      ctx.fillStyle = glow;
      ctx.beginPath();
      ctx.arc(p.xy.x, p.xy.y, radius * 3.1, 0, Math.PI * 2);
      ctx.fill();

      // Core dot
      ctx.fillStyle = s.color;
      ctx.beginPath();
      ctx.arc(p.xy.x, p.xy.y, radius, 0, Math.PI * 2);
      ctx.fill();

      if (isSelected) {
        ctx.strokeStyle = "#f2d189";
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.arc(p.xy.x, p.xy.y, radius + 6, 0, Math.PI * 2);
        ctx.stroke();
      }

      // Labels (hide target star label during Star Hunt until hint or found)
      const hideForHunt =
        state.playing &&
        state.mode === "hunt" &&
        !state.hintShown &&
        state.target &&
        state.target.star &&
        state.target.star.id === s.id;

      if (state.showLabels && !hideForHunt && (s.mag <= 2.2 || s.id === "polaris" || isSelected)) {
        ctx.font = s.mag <= 1.2 ? `600 11px "Segoe UI", sans-serif` : `10px "Segoe UI", sans-serif`;
        ctx.fillStyle = isSelected ? "#f2d189" : "rgba(235, 241, 255, 0.82)";
        ctx.textAlign = "left";
        ctx.textBaseline = "middle";
        ctx.fillText(s.name, p.xy.x + radius + 5, p.xy.y - 1);
      }
    }

    // Hint pulse on Star Hunt target
    if (state.playing && state.hintShown && state.target && state.target.type === "star") {
      const p = projected[state.target.star.id];
      if (p && p.alt >= 0) {
        const pulse = 18 + Math.sin(timeSec * 5) * 6;
        ctx.strokeStyle = "rgba(103, 212, 245, 0.85)";
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(p.xy.x, p.xy.y, pulse, 0, Math.PI * 2);
        ctx.stroke();
      }
    }

    // Error / Hit feedback line
    if (state.lastFeedbackLine) {
      const fl = state.lastFeedbackLine;
      const alpha = Math.max(0, 1 - fl.age / fl.maxAge);
      const a = azAltToXY(fl.fromAz, fl.fromAlt);
      const b = azAltToXY(fl.toAz, fl.toAlt);
      ctx.save();
      ctx.setLineDash([5, 5]);
      ctx.strokeStyle = fl.hit
        ? `rgba(88, 224, 157, ${alpha})`
        : `rgba(242, 116, 116, ${alpha})`;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.lineTo(b.x, b.y);
      ctx.stroke();
      ctx.restore();
    }

    // Expanding pulse rings
    for (const pe of state.pulseEffects) {
      const t = pe.age / pe.maxAge;
      const p = azAltToXY(pe.az, pe.alt);
      ctx.save();
      ctx.globalAlpha = Math.max(0, 1 - t);
      ctx.strokeStyle = pe.color;
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      ctx.arc(p.x, p.y, 10 + t * 44, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // Brass Compass Sighting Alidade & Reticle
    const aimXY = azAltToXY(state.aimAz, state.aimAlt);
    const theta = (state.aimAz - 90) * DEG;
    const rimX = cx + Math.cos(theta) * skyR;
    const rimY = cy + Math.sin(theta) * skyR;

    // Sweeping compass needle line
    ctx.strokeStyle = "rgba(242, 209, 137, 0.45)";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(cx, cy);
    ctx.lineTo(rimX, rimY);
    ctx.stroke();

    // Pointer triangle on horizon edge
    ctx.save();
    ctx.translate(rimX, rimY);
    ctx.rotate(theta + Math.PI / 2);
    ctx.fillStyle = "#f2d189";
    ctx.beginPath();
    ctx.moveTo(0, -10);
    ctx.lineTo(-6, 3);
    ctx.lineTo(6, 3);
    ctx.closePath();
    ctx.fill();
    ctx.restore();

    // Sighting crosshair reticle
    ctx.save();
    ctx.translate(aimXY.x, aimXY.y);
    ctx.strokeStyle = "#f2d189";
    ctx.lineWidth = 1.8;
    ctx.beginPath();
    ctx.arc(0, 0, 12, 0, Math.PI * 2);
    ctx.stroke();

    ctx.strokeStyle = "#67d4f5";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(-18, 0);
    ctx.lineTo(-6, 0);
    ctx.moveTo(6, 0);
    ctx.lineTo(18, 0);
    ctx.moveTo(0, -18);
    ctx.lineTo(0, -6);
    ctx.moveTo(0, 6);
    ctx.lineTo(0, 18);
    ctx.stroke();

    ctx.fillStyle = "#f2d189";
    ctx.beginPath();
    ctx.arc(0, 0, 2.2, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();

    // Zenith brass pin
    ctx.fillStyle = "#d9ae62";
    ctx.beginPath();
    ctx.arc(cx, cy, 3.2, 0, Math.PI * 2);
    ctx.fill();

    // Floating score texts
    for (const ft of state.floatingTexts) {
      const t = ft.age / ft.maxAge;
      ctx.save();
      ctx.globalAlpha = Math.max(0, 1 - t);
      ctx.font = `700 14px "Segoe UI", sans-serif`;
      ctx.textAlign = "center";
      ctx.fillStyle = ft.color;
      ctx.fillText(ft.text, ft.x, ft.y - t * 26);
      ctx.restore();
    }

    ctx.restore();
  }

  // ---------------------------------------------------------------------------
  // Main Loop
  // ---------------------------------------------------------------------------
  let lastTs = performance.now();

  function tick(ts) {
    const dt = Math.min(0.05, Math.max(0, (ts - lastTs) / 1000));
    lastTs = ts;

    // Keyboard movement
    const azSpeed = 68;
    const altSpeed = 48;
    const skySpeed = 160; // minutes per second
    let moved = false;

    if (state.keys.has("arrowleft") || state.keys.has("a")) {
      state.aimAz = normalizeDeg(state.aimAz - azSpeed * dt);
      moved = true;
    }
    if (state.keys.has("arrowright") || state.keys.has("d")) {
      state.aimAz = normalizeDeg(state.aimAz + azSpeed * dt);
      moved = true;
    }
    if (state.keys.has("arrowup") || state.keys.has("w")) {
      state.aimAlt = Math.min(90, state.aimAlt + altSpeed * dt);
      moved = true;
    }
    if (state.keys.has("arrowdown") || state.keys.has("s")) {
      state.aimAlt = Math.max(0, state.aimAlt - altSpeed * dt);
      moved = true;
    }
    if (state.keys.has("q")) {
      state.minutesOfDay = ((state.minutesOfDay - skySpeed * dt) % 1440 + 1440) % 1440;
      moved = true;
    }
    if (state.keys.has("e")) {
      state.minutesOfDay = (state.minutesOfDay + skySpeed * dt) % 1440;
      moved = true;
    }
    if (moved) {
      if (state.mode === "explore") updateInspector(state.selectedStarId);
      updateReadouts();
    }

    // Countdown timer in active games
    if (state.playing && state.mode !== "explore") {
      state.timeLeft -= dt;
      if (state.timeLeft <= 0) {
        state.timeLeft = 0;
        endGame();
      } else {
        updateReadouts();
      }
    }

    // Update effects
    state.pulseEffects = state.pulseEffects.filter((pe) => {
      pe.age += dt;
      return pe.age < pe.maxAge;
    });
    state.floatingTexts = state.floatingTexts.filter((ft) => {
      ft.age += dt;
      return ft.age < ft.maxAge;
    });
    if (state.lastFeedbackLine) {
      state.lastFeedbackLine.age += dt;
      if (state.lastFeedbackLine.age >= state.lastFeedbackLine.maxAge) {
        state.lastFeedbackLine = null;
      }
    }

    // Render frame
    const { size } = state.geom;
    ctx.clearRect(0, 0, size, size);
    const lst = getLSTHours();
    drawBrassRing(lst);
    drawSkyDome(lst, ts / 1000);

    requestAnimationFrame(tick);
  }

  // Initialize
  resizeCanvas();
  updateReadouts();
  requestAnimationFrame(tick);
})();
