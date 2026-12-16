import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { campAmbience, CampAmbienceLevels } from './audio/campAmbience';
import { foleySynth } from './audio/foleySynth';
import {
  CampBookmark,
  CampBridge,
  CampGitRepo,
  CampMediaTrack,
  CampPowerAction,
  CampRecentFile,
  CampTelemetry,
  CampVault,
  MockCampBridge,
} from './bridge/campBridge';
import {
  InteractiveRect,
  isOverlayMode,
  isTauriRuntime,
  MockShellBridge,
  ShellBridge,
} from './bridge/shellBridge';
import { TauriCampBridge } from './bridge/tauriCampBridge';
import { TauriShellBridge } from './bridge/tauriShellBridge';
import { ArthursLedger, LedgerTab } from './components/ArthursLedger';
import { CampDebugPill } from './components/CampDebugPill';
import { CampHotspots } from './components/CampHotspots';
import { CampSceneCanvas } from './components/CampSceneCanvas';
import { CoresHud } from './components/CoresHud';
import { DeadEyeOverlay } from './components/DeadEyeOverlay';
import { CampTelegramItem, StationDrawer } from './components/StationDrawer';
import { TelegramToastStack, ToastNotice } from './components/TelegramToast';
import { WeaponWheel } from './components/WeaponWheel';
import {
  CAMP_STATIONS,
  CampStationId,
  evaluateCampAtmosphere,
  formatClock24,
  getLocalDecimalHours,
} from './utils/campClock';
import {
  advanceHonor,
  BountyItem,
  INITIAL_BOUNTIES,
  isCampHomeScreenActive,
  isCursorInCoresCorner,
} from './utils/frontierState';
import { WHEEL_RINGS, WheelSlotItem } from './utils/wheelMath';

const STORAGE_BOUNTIES_KEY = 'frontiershell.bounties.v1';
const STORAGE_HONOR_KEY = 'frontiershell.honor.v1';

const INITIAL_TELEGRAMS: CampTelegramItem[] = [
  {
    id: 'tg-1',
    sender: 'Tauri v2 Host Bridge',
    subject: 'WebView2 transparent camp canvas & native Win32 hit-testing active',
    time: '08:15',
    acknowledged: false,
  },
  {
    id: 'tg-2',
    sender: 'Valentine Post · Git Remote',
    subject: 'Living Camp v2.0.0 stations synced to local repos & vaults',
    time: '07:42',
    acknowledged: false,
  },
  {
    id: 'tg-3',
    sender: 'Camp Quartermaster',
    subject: 'Kerosene lantern sequence armed for 16:40 dusk transition',
    time: '06:30',
    acknowledged: true,
  },
];

const DEFAULT_MEDIA: CampMediaTrack = {
  id: 'gsmtc-idle',
  title: 'No Active Camp Gramophone Media',
  artist: 'Windows Media Session Idle',
  album: 'Play Spotify, browser, or local audio',
  duration_sec: 0,
  elapsed_sec: 0,
  playing: false,
} as unknown as CampMediaTrack;

const INITIAL_MEDIA_STATE: CampMediaTrack = {
  id: DEFAULT_MEDIA.id,
  title: DEFAULT_MEDIA.title,
  artist: DEFAULT_MEDIA.artist,
  album: DEFAULT_MEDIA.album,
  durationSec: 0,
  elapsedSec: 0,
  playing: false,
};

const DEFAULT_TELEMETRY: CampTelemetry = {
  cpuUsage: 24,
  ramUsage: 54,
  ramUsedGb: 4.3,
  ramTotalGb: 8.0,
  batteryPercent: 84,
  batteryCharging: false,
  networkMbps: 32,
  pingMs: 18,
  gpuFrameMs: 8.2,
  vramMb: 44,
  ecoFpsCap: 60,
  history: {
    cpu: [21, 26, 23, 29, 25, 22, 27, 24, 21, 25, 24, 23],
    ram: [52, 53, 53, 54, 55, 54, 53, 54, 55, 54, 54, 54],
    battery: [86, 86, 85, 85, 85, 85, 84, 84, 84, 84, 84, 84],
    network: [18, 29, 24, 41, 36, 22, 31, 38, 27, 34, 30, 32],
  },
};

function loadSavedBounties(): BountyItem[] {
  if (typeof window === 'undefined') return INITIAL_BOUNTIES;
  try {
    const raw = window.localStorage.getItem(STORAGE_BOUNTIES_KEY);
    if (!raw) return INITIAL_BOUNTIES;
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) && parsed.length > 0 ? parsed : INITIAL_BOUNTIES;
  } catch {
    return INITIAL_BOUNTIES;
  }
}

function loadSavedHonor(): number {
  if (typeof window === 'undefined') return 68;
  try {
    const raw = window.localStorage.getItem(STORAGE_HONOR_KEY);
    if (!raw) return 68;
    const num = Number(raw);
    return Number.isFinite(num) ? Math.max(0, Math.min(100, num)) : 68;
  } catch {
    return 68;
  }
}

export default function App() {
  const overlayMode = useMemo(() => isOverlayMode(), []);
  const tauriRuntime = useMemo(() => isTauriRuntime(), []);

  const shellBridgeRef = useRef<ShellBridge | null>(null);
  if (!shellBridgeRef.current) {
    shellBridgeRef.current = tauriRuntime ? new TauriShellBridge() : new MockShellBridge(false);
  }

  const campBridgeRef = useRef<CampBridge | null>(null);
  if (!campBridgeRef.current) {
    campBridgeRef.current = tauriRuntime ? new TauriCampBridge() : new MockCampBridge(true);
  }

  // Unified Single-WebView Camp Home Mode (launches directly into Living Camp on startup)
  const [campOpen, setCampOpen] = useState<boolean>(true);
  const [hudVisible, setHudVisible] = useState<boolean>(true);

  // Real-Time 5-Phase Local Clock (with optional Debug Pill override)
  const [liveHours, setLiveHours] = useState<number>(() => getLocalDecimalHours());
  const [overrideHours, setOverrideHours] = useState<number | null>(null);
  const effectiveHours = overrideHours ?? liveHours;
  const atmosphere = useMemo(() => evaluateCampAtmosphere(effectiveHours), [effectiveHours]);

  // Spatial Station & Overlay State
  const [hoveredStation, setHoveredStation] = useState<CampStationId | null>(null);
  const [activeStation, setActiveStation] = useState<CampStationId | null>(null);
  const [deadEyeActive, setDeadEyeActive] = useState(false);
  const [ledgerOpen, setLedgerOpen] = useState(false);
  const [ledgerTab, setLedgerTab] = useState<LedgerTab>('bounties');
  const [wheelOpen, setWheelOpen] = useState(false);
  const [wheelRingIndex, setWheelRingIndex] = useState(0);
  const [wheelActiveSlot, setWheelActiveSlot] = useState<number | null>(null);
  const [coresPinned, setCoresPinned] = useState(false);
  const [coresCornerHover, setCoresCornerHover] = useState(false);
  const [windowFocused, setWindowFocused] = useState<boolean>(() =>
    typeof document !== 'undefined' ? document.hasFocus() : true,
  );
  const [documentVisible, setDocumentVisible] = useState<boolean>(() =>
    typeof document !== 'undefined' ? document.visibilityState === 'visible' : true,
  );
  const coresCornerHoverRef = useRef(false);
  coresCornerHoverRef.current = coresCornerHover;

  const isHomeScreen =
    campOpen &&
    isCampHomeScreenActive({
      activeStation,
      ledgerOpen,
      wheelOpen,
      deadEyeActive,
      windowFocused,
      documentVisible,
    });
  const isHomeScreenRef = useRef(isHomeScreen);
  isHomeScreenRef.current = isHomeScreen;

  // CampBridge Data State
  const [telemetry, setTelemetry] = useState<CampTelemetry>(DEFAULT_TELEMETRY);
  const [media, setMedia] = useState<CampMediaTrack>(INITIAL_MEDIA_STATE);
  const [gitRepos, setGitRepos] = useState<CampGitRepo[]>([]);
  const [vaults, setVaults] = useState<CampVault[]>([]);
  const [recentFiles, setRecentFiles] = useState<CampRecentFile[]>([]);
  const [bookmarks, setBookmarks] = useState<CampBookmark[]>([]);

  // Bounties, Telegrams, Honor & Toasts
  const [bounties, setBounties] = useState<BountyItem[]>(loadSavedBounties);
  const [honor, setHonor] = useState<number>(loadSavedHonor);
  const [telegrams, setTelegrams] = useState<CampTelegramItem[]>(INITIAL_TELEGRAMS);
  const [recentlySealedId, setRecentlySealedId] = useState<string | null>(null);
  const [toasts, setToasts] = useState<ToastNotice[]>([]);

  // Audio & Simulation Controls
  const [muted, setMuted] = useState(false);
  const [ambienceLevels, setAmbienceLevels] = useState<CampAmbienceLevels>(() =>
    campAmbience.getLevels(),
  );
  const [ambiencePlaying, setAmbiencePlaying] = useState(false);
  const [simulatedCpu, setSimulatedCpu] = useState<number | null>(null);
  const [simulatedAudio, setSimulatedAudio] = useState<number>(0);
  const [liveAudioEnergy, setLiveAudioEnergy] = useState<number>(0);
  const [lowBattery, setLowBattery] = useState(false);

  // Refs for Tab hold-to-open & release-to-execute without stale closures
  const wheelHeldRef = useRef(false);
  const wheelStateRef = useRef({ wheelOpen, wheelRingIndex, wheelActiveSlot });
  wheelStateRef.current = { wheelOpen, wheelRingIndex, wheelActiveSlot };

  // Persist bounties & honor locally
  useEffect(() => {
    try {
      window.localStorage.setItem(STORAGE_BOUNTIES_KEY, JSON.stringify(bounties));
      window.localStorage.setItem(STORAGE_HONOR_KEY, String(honor));
    } catch {
      // Ignore storage quota issues in restricted webviews
    }
  }, [bounties, honor]);

  const dismissToast = useCallback((id: string) => {
    setToasts((prev) => prev.filter((t) => t.id !== id));
  }, []);

  const pushToast = useCallback((notice: Omit<ToastNotice, 'id'>) => {
    const id = `toast-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
    setToasts((prev) => [{ ...notice, id }, ...prev].slice(0, 3));
    window.setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 4200);
  }, []);

  // Tick local clock every 15 seconds when in Live Clock mode
  useEffect(() => {
    if (!campOpen) return;
    const id = window.setInterval(() => {
      setLiveHours(getLocalDecimalHours());
    }, 15000);
    return () => window.clearInterval(id);
  }, [campOpen]);

  // Poll procedural ambience energy gently (10Hz) ONLY while Camp Home Mode is active
  useEffect(() => {
    if (!campOpen) {
      setLiveAudioEnergy(0);
      return;
    }
    const id = window.setInterval(() => {
      const sampled = campAmbience.sampleEnergy();
      setLiveAudioEnergy(Math.min(1, sampled + simulatedAudio));
    }, 100);
    return () => window.clearInterval(id);
  }, [campOpen, simulatedAudio]);

  const handleOpenStation = useCallback((id: CampStationId) => {
    setCampOpen(true);
    setWheelOpen(false);
    setLedgerOpen(false);
    setHoveredStation(null);
    setActiveStation(id);
    foleySynth.play('pageTurn');
  }, []);

  const handleCloseStation = useCallback(() => {
    setActiveStation(null);
    foleySynth.play('deadEyeOut');
  }, []);

  const handleToggleCamp = useCallback((force?: boolean) => {
    setCampOpen((prev) => {
      const next = typeof force === 'boolean' ? force : !prev;
      if (next !== prev) {
        foleySynth.play(next ? 'pageTurn' : 'deadEyeOut');
        if (!next) {
          setActiveStation(null);
          setHoveredStation(null);
          setCoresCornerHover(false);
          coresCornerHoverRef.current = false;
        }
      }
      return next;
    });
  }, []);

  const handleToggleDeadEye = useCallback(
    (force?: boolean) => {
      setDeadEyeActive((prev) => {
        const next = typeof force === 'boolean' ? force : !prev;
        if (next !== prev) {
          foleySynth.play(next ? 'deadEyeIn' : 'deadEyeOut');
          shellBridgeRef.current?.setFocusAssist(next);
          if (next) {
            setActiveStation(null);
            setWheelOpen(false);
            pushToast({
              kicker: 'DEAD EYE ENGAGED',
              title: 'Focus Assist Active',
              detail: 'Notifications muted · Brass pocket watch armed.',
              tone: 'crimson',
            });
          }
        }
        return next;
      });
    },
    [pushToast],
  );

  const handleToggleLedger = useCallback((force?: boolean, tab?: LedgerTab) => {
    if (tab) setLedgerTab(tab);
    setLedgerOpen((prev) => {
      const next = typeof force === 'boolean' ? force : !prev;
      if (next !== prev) {
        foleySynth.play('pageTurn');
        if (next) {
          setActiveStation(null);
          setWheelOpen(false);
          wheelHeldRef.current = false;
        }
      }
      return next;
    });
  }, []);

  const handleToggleWheel = useCallback(() => {
    setWheelOpen((prev) => {
      const next = !prev;
      if (next) {
        setActiveStation(null);
        setLedgerOpen(false);
        setWheelActiveSlot(null);
        foleySynth.play('wheelOpen');
      }
      return next;
    });
  }, []);

  const handleToggleMute = useCallback(() => {
    setMuted((m) => {
      const next = !m;
      foleySynth.setMuted(next);
      campAmbience.setMuted(next);
      shellBridgeRef.current?.setFoleyMuted?.(next);
      return next;
    });
  }, []);

  // Hydrate CampBridge data & subscribe to both CampBridge and ShellBridge host events
  useEffect(() => {
    const campBridge = campBridgeRef.current!;
    const shellBridge = shellBridgeRef.current!;

    campBridge.getSystemTelemetry().then(setTelemetry).catch(() => {});
    campBridge.getMediaState().then(setMedia).catch(() => {});
    campBridge.getGitRepos().then(setGitRepos).catch(() => {});
    campBridge.getPinnedVaults().then(setVaults).catch(() => {});
    campBridge.getRecentFiles().then(setRecentFiles).catch(() => {});
    campBridge.getBookmarks().then(setBookmarks).catch(() => {});

    const unsubCamp = campBridge.onHostEvent((event) => {
      if (event.type === 'telemetry') {
        setTelemetry(event.payload as unknown as CampTelemetry);
      } else if (event.type === 'media') {
        setMedia(event.payload as unknown as CampMediaTrack);
      } else if (event.type === 'toast') {
        const p = event.payload;
        pushToast({
          kicker: typeof p.kicker === 'string' ? p.kicker : 'Camp Dispatch',
          title: typeof p.title === 'string' ? p.title : 'Action Dispatched',
          detail: typeof p.subtitle === 'string' ? p.subtitle : '',
          tone: p.tone === 'crimson' || p.tone === 'parchment' ? p.tone : 'brass',
        });
      }
    });

    const unsubShell = shellBridge.onHostEvent((event) => {
      if (event.type === 'toast') {
        pushToast({
          kicker: event.kicker,
          title: event.title,
          detail: event.detail,
          tone: event.tone ?? 'brass',
        });
      } else if (event.type === 'toggleCamp') {
        handleToggleCamp();
      } else if (event.type === 'toggleWheel') {
        handleToggleWheel();
      } else if (event.type === 'toggleDeadEye') {
        handleToggleDeadEye();
      } else if (event.type === 'toggleLedger') {
        handleToggleLedger();
      } else if (event.type === 'toggleHudVisibility') {
        setHudVisible((prev) => !prev);
      } else if (event.type === 'toggleMute') {
        handleToggleMute();
      } else if (event.type === 'ambienceDuck') {
        campAmbience.setAutoDucked(event.ducked);
      }
    });

    return () => {
      unsubCamp();
      unsubShell();
      campBridge.dispose?.();
      shellBridge.dispose();
      campAmbience.stop();
    };
  }, [handleToggleCamp, handleToggleDeadEye, handleToggleLedger, handleToggleMute, handleToggleWheel, pushToast]);

  // Refresh Camp repo/vault/recent-file data whenever Camp Home Mode re-opens
  useEffect(() => {
    if (!campOpen) return;
    const bridge = campBridgeRef.current;
    if (!bridge) return;
    bridge.getGitRepos().then(setGitRepos).catch(() => {});
    bridge.getPinnedVaults().then(setVaults).catch(() => {});
    bridge.getRecentFiles().then(setRecentFiles).catch(() => {});
    bridge.getMediaState().then(setMedia).catch(() => {});
  }, [campOpen]);

  const handleToggleBounty = useCallback(
    (id: string) => {
      setBounties((prev) =>
        prev.map((b) => {
          if (b.id !== id) return b;
          const nextDone = !b.completed;
          if (nextDone) {
            setHonor((h) => advanceHonor(h, 8));
            setRecentlySealedId(id);
            foleySynth.play('waxSeal');
            window.setTimeout(() => foleySynth.play('bountyComplete'), 90);
            pushToast({
              kicker: 'Bounty Wax-Sealed',
              title: 'Bounty Claimed · +8 Honor',
              detail: b.title,
              tone: 'crimson',
            });
          } else {
            setHonor((h) => advanceHonor(h, -4));
            foleySynth.play('wheelTick');
          }
          return { ...b, completed: nextDone };
        }),
      );
    },
    [pushToast],
  );

  const handleAddBounty = useCallback(
    (title: string) => {
      const next: BountyItem = {
        id: `bounty-${Date.now()}`,
        title,
        reward: '+10 Honor',
        category: 'Camp',
        completed: false,
      };
      setBounties((prev) => [next, ...prev]);
      foleySynth.play('wheelSelect');
      pushToast({
        kicker: 'Oak Post Updated',
        title: 'New Bounty Pinned',
        detail: title,
        tone: 'parchment',
      });
    },
    [pushToast],
  );

  const handleAckTelegram = useCallback((id: string) => {
    setTelegrams((prev) => prev.map((t) => (t.id === id ? { ...t, acknowledged: true } : t)));
    foleySynth.play('wheelTick');
  }, []);

  const handleLaunchApp = useCallback(
    async (appId: string, label: string, detail?: string) => {
      foleySynth.play('wheelSelect');
      const res = await campBridgeRef.current?.launchApp(appId, { label, detail });
      if (res?.ok !== false && campOpen) {
        setActiveStation(null);
        setCampOpen(false);
      }
    },
    [campOpen],
  );

  const handleOpenPath = useCallback(
    async (path: string) => {
      foleySynth.play('wheelSelect');
      const res = await campBridgeRef.current?.openPath(path);
      if (res?.ok !== false && campOpen) {
        setActiveStation(null);
        setCampOpen(false);
      }
    },
    [campOpen],
  );

  const handleOpenUrl = useCallback(
    async (url: string) => {
      foleySynth.play('wheelSelect');
      const res = await campBridgeRef.current?.openUrl(url);
      if (res?.ok !== false && campOpen) {
        setActiveStation(null);
        setCampOpen(false);
      }
    },
    [campOpen],
  );

  const handleControlMedia = useCallback(async (cmd: 'toggle' | 'next' | 'prev') => {
    foleySynth.play('wheelTick');
    const updated = await campBridgeRef.current?.controlMedia(cmd);
    if (updated) setMedia(updated);
  }, []);

  const handlePowerAction = useCallback(async (action: CampPowerAction) => {
    foleySynth.play('wheelSelect');
    if (action === 'mute') {
      setMuted((m) => {
        const next = !m;
        foleySynth.setMuted(next);
        campAmbience.setMuted(next);
        shellBridgeRef.current?.setFoleyMuted?.(next);
        return next;
      });
    }
    await campBridgeRef.current?.setPowerMode(action);
  }, []);

  const handleAmbienceChange = useCallback((ch: keyof CampAmbienceLevels, val: number) => {
    campAmbience.setChannel(ch, val);
    setAmbienceLevels(campAmbience.getLevels());
    setAmbiencePlaying(campAmbience.isRunning());
  }, []);

  const handleAmbienceToggle = useCallback(() => {
    if (campAmbience.isRunning()) {
      campAmbience.stop();
      setAmbiencePlaying(false);
    } else {
      campAmbience.start();
      setAmbiencePlaying(true);
    }
    foleySynth.play('wheelTick');
  }, []);

  const handleAmbiencePreset = useCallback((preset: CampAmbienceLevels) => {
    campAmbience.applyPreset(preset);
    setAmbienceLevels(campAmbience.getLevels());
    setAmbiencePlaying(true);
    foleySynth.play('wheelSelect');
  }, []);

  const handleToggleLowBattery = useCallback(() => {
    setLowBattery((prev) => {
      const next = !prev;
      if (campBridgeRef.current instanceof MockCampBridge) {
        campBridgeRef.current.setForceLowBattery(next);
      }
      foleySynth.play('wheelTick');
      if (next) {
        pushToast({
          kicker: 'Heart Core Critical',
          title: 'Battery Reserve at 12%',
          detail: 'Connect camp charger or engage 30 FPS Eco Cap.',
          tone: 'crimson',
        });
      }
      return next;
    });
  }, [pushToast]);

  const handleExecuteWheelSlot = useCallback(
    (slot: WheelSlotItem) => {
      setWheelOpen(false);
      setWheelActiveSlot(null);
      wheelHeldRef.current = false;
      if (slot.actionId === 'system:dead-eye' || slot.actionId === 'toggle:deadeye') {
        handleToggleDeadEye();
        return;
      }
      if (slot.actionId === 'toggle:eco' || slot.actionId === 'system:eco-mode') {
        handlePowerAction(telemetry.ecoFpsCap === 60 ? 'eco-30' : 'eco-60');
        return;
      }
      if (slot.actionId === 'system:mute' || slot.actionId === 'toggle:mute') {
        handleToggleMute();
        return;
      }
      handleLaunchApp(slot.actionId, slot.label, slot.subtitle);
    },
    [
      handleLaunchApp,
      handlePowerAction,
      handleToggleDeadEye,
      handleToggleMute,
      telemetry.ecoFpsCap,
    ],
  );

  const handleDeadEyeSessionComplete = useCallback(
    (minutes: number) => {
      const boost = minutes >= 50 ? 18 : 12;
      setHonor((h) => advanceHonor(h, boost));
      pushToast({
        kicker: 'Dead Eye Complete',
        title: `${minutes}m Focus Logged · +${boost} Honor`,
        detail: 'Camp standing increased across FrontierOS.',
        tone: 'brass',
      });
    },
    [pushToast],
  );

  // Clear corner-hover immediately whenever leaving the focused home screen
  useEffect(() => {
    if (!isHomeScreen && coresCornerHoverRef.current) {
      coresCornerHoverRef.current = false;
      setCoresCornerHover(false);
    }
  }, [isHomeScreen]);

  // Passive lower-left corner proximity listener — active ONLY on the focused Camp Home Screen
  useEffect(() => {
    const clearCornerHover = () => {
      if (coresCornerHoverRef.current) {
        coresCornerHoverRef.current = false;
        setCoresCornerHover(false);
      }
    };

    const onPointerMove = (e: PointerEvent) => {
      if (
        !isHomeScreenRef.current ||
        !document.hasFocus() ||
        document.visibilityState !== 'visible'
      ) {
        clearCornerHover();
        return;
      }

      const next = isCursorInCoresCorner(
        e.clientX,
        e.clientY,
        window.innerWidth,
        window.innerHeight,
        coresCornerHoverRef.current,
      );
      if (next !== coresCornerHoverRef.current) {
        coresCornerHoverRef.current = next;
        setCoresCornerHover(next);
      }
    };

    const onFocus = () => setWindowFocused(true);
    const onBlur = () => {
      setWindowFocused(false);
      clearCornerHover();
    };
    const onVisibilityChange = () => {
      const visible = document.visibilityState === 'visible';
      setDocumentVisible(visible);
      if (!visible) clearCornerHover();
    };

    window.addEventListener('pointermove', onPointerMove, { passive: true });
    document.documentElement.addEventListener('mouseleave', clearCornerHover);
    window.addEventListener('focus', onFocus);
    window.addEventListener('blur', onBlur);
    document.addEventListener('visibilitychange', onVisibilityChange);
    return () => {
      window.removeEventListener('pointermove', onPointerMove);
      document.documentElement.removeEventListener('mouseleave', clearCornerHover);
      window.removeEventListener('focus', onFocus);
      window.removeEventListener('blur', onBlur);
      document.removeEventListener('visibilitychange', onVisibilityChange);
    };
  }, []);

  // Global keyboard shortcuts (Alt+C Camp Home, Ctrl+S Cores, Tab Wheel, D Dead Eye, J Ledger, 1-6 Stations, Esc Close)
  useEffect(() => {
    const isTypingTarget = (el: EventTarget | null) => {
      if (!(el instanceof HTMLElement)) return false;
      const tag = el.tagName.toLowerCase();
      return tag === 'input' || tag === 'textarea' || el.isContentEditable;
    };

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.altKey && !e.ctrlKey && !e.metaKey && e.key.toLowerCase() === 'c') {
        e.preventDefault();
        handleToggleCamp();
        return;
      }

      if (e.ctrlKey && !e.metaKey && !e.altKey && e.key.toLowerCase() === 's') {
        e.preventDefault();
        setCoresPinned((prev) => {
          const next = !prev;
          if (!next) {
            coresCornerHoverRef.current = false;
            setCoresCornerHover(false);
          }
          foleySynth.play('wheelTick');
          return next;
        });
        return;
      }

      if (e.key === 'Escape') {
        if (wheelStateRef.current.wheelOpen) {
          setWheelOpen(false);
          wheelHeldRef.current = false;
          return;
        }
        if (activeStation) {
          handleCloseStation();
          return;
        }
        if (ledgerOpen) {
          handleToggleLedger(false);
          return;
        }
        if (deadEyeActive) {
          handleToggleDeadEye(false);
          return;
        }
        if (coresPinned) {
          setCoresPinned(false);
          return;
        }
        if (campOpen) {
          handleToggleCamp(false);
        }
        return;
      }

      if (isTypingTarget(e.target)) return;

      if (e.key === 'Tab') {
        e.preventDefault();
        if (!e.repeat && !wheelStateRef.current.wheelOpen) {
          wheelHeldRef.current = true;
          setActiveStation(null);
          setLedgerOpen(false);
          setWheelActiveSlot(null);
          setWheelOpen(true);
          foleySynth.play('wheelOpen');
        }
        return;
      }

      const k = e.key.toLowerCase();
      if (k === 'd' && !e.ctrlKey && !e.metaKey && !e.altKey) {
        e.preventDefault();
        handleToggleDeadEye();
        return;
      }
      if (k === 'j' && !e.ctrlKey && !e.metaKey && !e.altKey) {
        e.preventDefault();
        handleToggleLedger();
        return;
      }

      // Direct 1-6 shortcuts for the 6 camp stations when Camp Home Mode is open
      if (campOpen && !e.ctrlKey && !e.metaKey && !e.altKey) {
        const matched = CAMP_STATIONS.find((s) => s.shortcut === k);
        if (matched) {
          e.preventDefault();
          handleOpenStation(matched.id);
        }
      }
    };

    const onKeyUp = (e: KeyboardEvent) => {
      if (e.key === 'Tab' && wheelStateRef.current.wheelOpen) {
        e.preventDefault();
        wheelHeldRef.current = false;
        const { wheelRingIndex: rIdx, wheelActiveSlot: sIdx } = wheelStateRef.current;
        if (sIdx !== null) {
          const ring = WHEEL_RINGS[rIdx];
          const slot = ring?.slots[sIdx];
          if (slot) {
            foleySynth.play('wheelSelect');
            handleExecuteWheelSlot(slot);
            return;
          }
        }
        setWheelOpen(false);
      }
    };

    const clearHeld = () => {
      if (wheelHeldRef.current) {
        wheelHeldRef.current = false;
        setWheelOpen(false);
      }
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    window.addEventListener('blur', clearHeld);
    return () => {
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
      window.removeEventListener('blur', clearHeld);
    };
  }, [
    activeStation,
    campOpen,
    coresPinned,
    deadEyeActive,
    handleCloseStation,
    handleExecuteWheelSlot,
    handleOpenStation,
    handleToggleCamp,
    handleToggleDeadEye,
    handleToggleLedger,
    ledgerOpen,
  ]);

  const coresVisible = campOpen
    ? (coresPinned && !wheelOpen && !ledgerOpen) || (coresCornerHover && isHomeScreen)
    : hudVisible && !wheelOpen && !ledgerOpen;

  // Report live interactive rects to Tauri v2 host for desktop click-through
  useEffect(() => {
    const isInteractiveNodeVisible = (node: HTMLElement): boolean => {
      const style = window.getComputedStyle(node);
      if (
        style.pointerEvents === 'none' ||
        style.visibility === 'hidden' ||
        style.visibility === 'collapse' ||
        style.display === 'none'
      ) {
        return false;
      }

      // Compound ancestor opacity because CSS opacity does not inherit, while display:none hides subtrees.
      // Do not reject on ancestor pointerEvents === 'none' since pointer-events is inherited and
      // children like TelegramToast and DeadEye watch explicitly opt back in with pointer-events-auto.
      let effectiveOpacity = 1;
      let current: HTMLElement | null = node;
      while (current) {
        const currentStyle = current === node ? style : window.getComputedStyle(current);
        if (currentStyle.display === 'none') {
          return false;
        }
        const opacity = Number.parseFloat(currentStyle.opacity);
        if (Number.isFinite(opacity)) {
          effectiveOpacity *= opacity;
          if (effectiveOpacity < 0.05) {
            return false;
          }
        }
        current = current.parentElement;
      }

      return true;
    };

    const report = () => {
      if (campOpen) {
        shellBridgeRef.current?.reportInteractiveRects([
          {
            id: 'living-camp-home',
            x: 0,
            y: 0,
            width: Math.max(1, Math.round(window.innerWidth)),
            height: Math.max(1, Math.round(window.innerHeight)),
          },
        ]);
        return;
      }

      const nodes = document.querySelectorAll<HTMLElement>('[data-interactive-region]');
      const rects: InteractiveRect[] = [];
      nodes.forEach((node) => {
        const id = node.getAttribute('data-interactive-region');
        if (!id) return;
        if (!isInteractiveNodeVisible(node)) return;
        const r = node.getBoundingClientRect();
        if (r.width > 0 && r.height > 0) {
          rects.push({
            id,
            x: Math.round(r.left),
            y: Math.round(r.top),
            width: Math.round(r.width),
            height: Math.round(r.height),
          });
        }
      });
      shellBridgeRef.current?.reportInteractiveRects(rects);
    };

    const rafId = window.requestAnimationFrame(report);
    const settleId = window.setTimeout(report, 180);
    window.addEventListener('resize', report);
    return () => {
      window.cancelAnimationFrame(rafId);
      window.clearTimeout(settleId);
      window.removeEventListener('resize', report);
    };
  }, [
    campOpen,
    activeStation,
    wheelOpen,
    deadEyeActive,
    ledgerOpen,
    hudVisible,
    coresVisible,
    toasts.length,
  ]);

  const campfireEcoActive = !telemetry.batteryCharging && telemetry.batteryPercent <= 25;

  return (
    <main
      className="relative w-screen h-screen overflow-hidden text-[#E6D9BE]"
      style={{
        backgroundColor: campOpen ? '#11100E' : overlayMode ? 'transparent' : '#11100E',
      }}
      data-testid="living-camp-dashboard"
      data-camp-open={campOpen ? 'true' : 'false'}
      data-mode={overlayMode ? 'overlay' : 'preview'}
      data-eco-mode={campfireEcoActive ? 'true' : 'false'}
      data-phase={atmosphere.phase}
      data-home-screen={isHomeScreen ? 'true' : 'false'}
    >
      {/* 1. Living Camp 2.5D WebGL Vista + Hotspots + Station Drawer (unmounted at 0% GPU when campOpen === false) */}
      {campOpen ? (
        <>
          <CampSceneCanvas
            atmosphere={atmosphere}
            hoveredStation={hoveredStation}
            activeStation={activeStation}
            cpuLoad={telemetry.cpuUsage}
            audioEnergy={liveAudioEnergy}
            ecoFpsCap={telemetry.ecoFpsCap}
          />

          {/* Subtle Bottom-Center Spatial Camp Clock & Phase Legend */}
          <div
            aria-hidden="true"
            className={`fixed bottom-5 left-1/2 -translate-x-1/2 z-10 pointer-events-none text-center transition-opacity duration-300 ${
              activeStation || ledgerOpen || wheelOpen ? 'opacity-0' : 'opacity-100'
            }`}
          >
            <div className="px-4 py-1.5 bg-[#11100E]/80 border border-[#C89F5D]/35 rounded-[2px] shadow-[0_8px_22px_rgba(0,0,0,0.65)] whitespace-nowrap">
              <p className="font-heading text-[11px] font-semibold tracking-[0.14em] uppercase text-[#C89F5D]">
                {atmosphere.phaseLabel} ·{' '}
                <span className="font-mono text-[#E6D9BE] tabular-nums">
                  {formatClock24(atmosphere.hours)}
                </span>
              </p>
              <p className="mt-0.5 font-mono text-[10px] text-[#C4B79E]/80">
                Click Landmarks · Alt+C Hide Camp · Tab Wheel · D Dead Eye · J Ledger · Ctrl+S Cores
              </p>
            </div>
          </div>

          <CampHotspots
            hoveredStation={hoveredStation}
            activeStation={activeStation}
            disabled={wheelOpen || ledgerOpen}
            onHoverStation={setHoveredStation}
            onOpenStation={handleOpenStation}
          />

          <StationDrawer
            stationId={activeStation}
            onClose={handleCloseStation}
            gitRepos={gitRepos}
            vaults={vaults}
            recentFiles={recentFiles}
            bookmarks={bookmarks}
            media={media}
            telemetry={telemetry}
            bounties={bounties}
            honor={honor}
            telegrams={telegrams}
            recentlySealedId={recentlySealedId}
            onToggleBounty={handleToggleBounty}
            onAddBounty={handleAddBounty}
            onAckTelegram={handleAckTelegram}
            onLaunchApp={handleLaunchApp}
            onOpenPath={handleOpenPath}
            onOpenUrl={handleOpenUrl}
            onControlMedia={handleControlMedia}
            onPowerAction={handlePowerAction}
            onOpenLedger={() => handleToggleLedger(true, 'bounties')}
            onEngageDeadEye={() => handleToggleDeadEye(true)}
            ambienceLevels={ambienceLevels}
            ambiencePlaying={ambiencePlaying}
            onAmbienceChange={handleAmbienceChange}
            onAmbienceToggle={handleAmbienceToggle}
            onAmbiencePreset={handleAmbiencePreset}
            muted={muted}
            onToggleMute={handleToggleMute}
            lowBattery={lowBattery}
            onToggleLowBattery={handleToggleLowBattery}
          />
        </>
      ) : null}

      {/* 2% GPU-Composited Animated Film Grain (automatically paused in Campfire Eco Mode) */}
      {!campfireEcoActive ? (
        <div aria-hidden="true" className="frontier-film-grain fixed inset-0 z-10 pointer-events-none" />
      ) : null}

      {/* 2. Dead Eye Focus Overlay (600ms Amber-Sepia Vignette + Top-Center Brass Pocket Watch) */}
      <DeadEyeOverlay
        active={deadEyeActive}
        onExit={() => handleToggleDeadEye(false)}
        onSessionComplete={handleDeadEyeSessionComplete}
      />

      {/* 3. Diegetic Cores HUD & Honor Bar */}
      <CoresHud
        telemetry={telemetry}
        honor={honor}
        visible={coresVisible}
        pinned={!campOpen || coresPinned}
        onOpenTelemetry={() => {
          setCoresPinned(false);
          coresCornerHoverRef.current = false;
          setCoresCornerHover(false);
          handleToggleLedger(true, 'telemetry');
        }}
      />

      {/* 4. Weapon Wheel (Hold Tab or Global Alt+Space) */}
      <WeaponWheel
        isOpen={wheelOpen}
        ringIndex={wheelRingIndex}
        activeSlotIndex={wheelActiveSlot}
        onRingChange={setWheelRingIndex}
        onActiveSlotChange={setWheelActiveSlot}
        onExecuteSlot={handleExecuteWheelSlot}
        onClose={() => {
          setWheelOpen(false);
          wheelHeldRef.current = false;
        }}
      />

      {/* 5. Arthur's Ledger Double-Page Journal (Shortcut J or Global Ctrl+Shift+J) */}
      <ArthursLedger
        isOpen={ledgerOpen}
        activeTab={ledgerTab}
        onTabChange={setLedgerTab}
        onClose={() => handleToggleLedger(false)}
        bounties={bounties}
        onToggleBounty={handleToggleBounty}
        onAddBounty={handleAddBounty}
        telemetry={telemetry}
        honor={honor}
        onExecuteAction={(actionId, payload) => {
          const label = typeof payload?.label === 'string' ? payload.label : actionId;
          const detail = typeof payload?.subtitle === 'string' ? payload.subtitle : undefined;
          handleLaunchApp(actionId, label, detail);
        }}
      />

      {/* 6. Top-Right Ink & Brass Telegram / Bounty Toasts */}
      <TelegramToastStack toasts={toasts} onDismiss={dismissToast} />

      {/* 7. Preview-Only Collapsible Debug Pill (auto-hidden in ?mode=overlay) */}
      {campOpen && !overlayMode ? (
        <CampDebugPill
          atmosphere={atmosphere}
          isLiveClock={overrideHours === null}
          simulatedCpu={simulatedCpu}
          currentCpu={telemetry.cpuUsage}
          simulatedAudio={simulatedAudio}
          activeStation={activeStation}
          muted={muted}
          onScrubHours={(h) => setOverrideHours(h)}
          onResetLiveClock={() => {
            setOverrideHours(null);
            setLiveHours(getLocalDecimalHours());
          }}
          onCpuChange={(cpu) => {
            setSimulatedCpu(cpu);
            if (campBridgeRef.current instanceof MockCampBridge) {
              campBridgeRef.current.setCpuOverride(cpu);
            }
          }}
          onAudioPulseChange={setSimulatedAudio}
          onSelectStation={handleOpenStation}
          onToggleWheel={handleToggleWheel}
          onToggleLedger={() => handleToggleLedger()}
          onToggleMute={handleToggleMute}
        />
      ) : null}

      {/* Quiet Overlay Key Hint in Preview Mode when Camp Home is hidden */}
      {!campOpen && !overlayMode ? (
        <div
          aria-hidden="true"
          className="fixed bottom-5 right-5 z-20 hidden sm:flex items-center gap-3 font-mono text-[11px] text-[#C89F5D]/70 pointer-events-none"
        >
          <span>Alt+C · Living Camp</span>
          <span>/</span>
          <span>Hold Tab · Wheel</span>
          <span>/</span>
          <span>D · Dead Eye</span>
          <span>/</span>
          <span>J · Ledger</span>
        </div>
      ) : null}
    </main>
  );
}
