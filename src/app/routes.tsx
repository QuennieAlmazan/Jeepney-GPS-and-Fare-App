import { type ReactNode, useEffect, useState } from "react";
import {
  ArrowLeft,
  ArrowRight,
  Bell,
  BusFront,
  Check,
  ChevronDown,
  ChevronRight,
  Clock3,
  Compass,
  Crosshair,
  Edit3,
  Gift,
  Heart,
  HelpCircle,
  History as HistoryIcon,
  Home as HomeIcon,
  LocateFixed,
  LogOut,
  Map as MapIcon,
  MapPin,
  Menu,
  Navigation,
  Phone,
  Plus,
  Search,
  Settings,
  ShieldCheck,
  Star,
  Tag,
  User,
  Users,
  WalletCards,
  X,
} from "lucide-react";
import { Link, Outlet, createBrowserRouter, useLocation, useNavigate } from "react-router";
import jeepFareLogo from "../assets/jeepfare-logo.png";

const navy = "#082B55";
const blue = "#1677FF";

function formatName(name: string) {
  return name
    .trim()
    .toLowerCase()
    .replace(/\b\p{L}/gu, (letter) => letter.toUpperCase());
}

function AppShell() {
  return (
    <main className="app-stage">
      <section className="phone-shell" aria-label="JeepFare Android application">
        <Outlet />
      </section>
    </main>
  );
}

function StatusBar({ light = false }: { light?: boolean }) {
  return (
    <div className={`status-bar ${light ? "text-white" : "text-[#082B55]"}`}>
      <span>9:41</span>
      <div className="flex items-center gap-1.5">
        <span className="signal-bars">
          <i />
          <i />
          <i />
          <i />
        </span>
        <span className="text-[10px] font-bold">5G</span>
        <span className="battery">
          <i />
        </span>
      </div>
    </div>
  );
}

function BottomNav() {
  const location = useLocation();
  const items = [
    { label: "Home", path: "/home", Icon: HomeIcon },
    { label: "Routes", path: "/routes", Icon: BusFront },
    { label: "History", path: "/history", Icon: HistoryIcon },
    { label: "Profile", path: "/profile", Icon: User },
  ];
  return (
    <nav className="bottom-nav" aria-label="Main navigation">
      {items.map(({ label, path, Icon }) => {
        const active = location.pathname === path;
        return (
          <Link key={label} to={path} className={active ? "active" : ""}>
            <span>
              <Icon size={21} strokeWidth={active ? 2.7 : 2} />
            </span>
            <small>{label}</small>
          </Link>
        );
      })}
    </nav>
  );
}

function Header({
  title,
  right,
  transparent = false,
}: {
  title: string;
  right?: ReactNode;
  transparent?: boolean;
}) {
  const navigate = useNavigate();
  return (
    <header className={`screen-header ${transparent ? "absolute-header" : ""}`}>
      <button className="icon-button" onClick={() => navigate(-1)} aria-label="Go back">
        <ArrowLeft size={21} />
      </button>
      <h1>{title}</h1>
      <div className="w-10 flex justify-end">{right}</div>
    </header>
  );
}

function JeepneyArt() {
  return (
    <div className="jeepney-art" aria-label="Blue Philippine jeepney illustration">
      <div className="jeep-roof-rail">
        <i />
        <i />
        <i />
      </div>
      <div className="jeep-sign">
        <strong>PHILCOA</strong>
        <span>SM NORTH</span>
      </div>
      <div className="jeep-window left">
        <span />
        <i />
      </div>
      <div className="jeep-window right">
        <span />
        <i />
      </div>
      <div className="jeep-route-strip">Biyaheng sigurado with JeepFare</div>
      <div className="jeep-chrome-wing left" />
      <div className="jeep-chrome-wing right" />
      <div className="jeep-front">
        <div className="headlight" />
        <div className="grill">
          <i />
          <i />
          <i />
          <i />
          <i />
        </div>
        <div className="headlight" />
      </div>
      <div className="jeep-plate">JPF 2025</div>
      <div className="bumper" />
      <div className="wheel one" />
      <div className="wheel two" />
    </div>
  );
}

function SplashScreen() {
  const navigate = useNavigate();
  return (
    <div className="screen splash-screen">
      <StatusBar light />
      <div className="splash-orbit orbit-a" />
      <div className="splash-orbit orbit-b" />
      <div className="relative z-10 flex flex-col items-center pt-24">
        <div className="brand-mark">
          <BusFront size={30} />
        </div>
        <div className="brand-word text-white mt-3">
          Jeep<span>Fare</span>
        </div>
        <p className="splash-subtitle">
          A GPS-Based Mobile Application for
          <br />
          Real-Time Jeepney Fare Calculation
        </p>
        <div className="splash-jeep-logo-wrap">
          <div className="splash-jeep-glow" />
          <img
            className="splash-jeep-logo"
            src={jeepFareLogo}
            alt="Blue Laguna Go Jeep illustrated jeepney"
          />
        </div>
      </div>
      <button
        className="splash-continue"
        onClick={() => navigate("/onboarding")}
        aria-label="Continue"
      >
        <ArrowRight size={22} />
      </button>
      <p className="absolute bottom-8 text-[10px] tracking-[.22em] text-blue-200/70">
        MADE FOR EVERY JUAN
      </p>
    </div>
  );
}

function OnboardingScreen() {
  const navigate = useNavigate();
  return (
    <div className="screen bg-white">
      <StatusBar />
      <div className="flex justify-end px-6 pt-3">
        <button onClick={() => navigate("/home")} className="text-sm font-semibold text-slate-400">
          Skip
        </button>
      </div>
      <div className="px-6 pt-10">
        <div className="onboard-visual">
          <div className="mini-map-lines" />
          <div className="fare-bubble">
            â‚±13.00<small>Estimated fare</small>
          </div>
          <div className="pin one">
            <MapPin size={19} fill="currentColor" />
          </div>
          <div className="pin two">
            <MapPin size={19} fill="currentColor" />
          </div>
          <div className="onboard-jeep">
            <JeepneyArt />
          </div>
        </div>
        <div className="mt-14">
          <span className="eyebrow">SMART COMMUTES</span>
          <h1 className="display-title mt-3">
            Know your fare
            <br />
            <span>before you ride.</span>
          </h1>
          <p className="mt-4 text-[15px] leading-6 text-slate-500">
            Get accurate jeepney fares, explore trusted routes, and travel around Laguna with
            confidence.
          </p>
        </div>
      </div>
      <div className="absolute bottom-8 left-6 right-6">
        <div className="mb-5 flex justify-center gap-2">
          <i className="h-2 w-6 rounded-full bg-[#1677FF]" />
          <i className="h-2 w-2 rounded-full bg-slate-200" />
          <i className="h-2 w-2 rounded-full bg-slate-200" />
        </div>
        <button className="primary-button" onClick={() => navigate("/profile-setup")}>
          Get started <ArrowRight size={19} />
        </button>
      </div>
    </div>
  );
}

function ProfileSetupScreen() {
  const navigate = useNavigate();
  const [fullName, setFullName] = useState("");
  const isValid = fullName.trim().length >= 3;

  function continueToHome() {
    if (!isValid) return;
    localStorage.setItem("jeepfare-full-name", fullName.trim());
    navigate("/home");
  }

  return (
    <div className="screen full-name-screen">
      <StatusBar />
      <div className="full-name-back"><button className="icon-button" onClick={() => navigate(-1)} aria-label="Go back"><ArrowLeft size={21} /></button></div>
      <div className="profile-setup setup-reference">
        <div className="setup-progress">
          <span />
          <span className="active" />
        </div>
        <div className="setup-user-icon">
          <User size={28} />
        </div>
        <span className="eyebrow">LET'S GET TO KNOW YOU</span>
        <h1 className="display-title mt-3">
          Enter your
          <br />
          <span>full name.</span>
        </h1>
        <p className="setup-description">
          Weâ€™ll use your name to personalize your JeepFare experience.
        </p>
        <form
          className="mt-8"
          onSubmit={(event) => {
            event.preventDefault();
            continueToHome();
          }}
        >
          <label className="name-field-label" htmlFor="full-name">
            FULL NAME
          </label>
          <div className="name-field">
            <User size={19} />
            <input
              id="full-name"
              name="fullName"
              type="text"
              autoComplete="name"
              value={fullName}
              onChange={(event) => setFullName(event.target.value)}
              placeholder="e.g. Juan Dela Cruz"
            />
            {isValid && (
              <span className="name-valid">
                <Check size={12} />
              </span>
            )}
          </div>
          <p className="name-helper">This will appear on your profile.</p>
          <button className="primary-button setup-continue" type="submit" disabled={!isValid}>
            Continue <ArrowRight size={19} />
          </button>
        </form>
      </div>
      <p className="setup-privacy">
        <ShieldCheck size={13} /> Your information stays private on this device.
      </p>
    </div>
  );
}

function MapCanvas({ route = false, full = false }: { route?: boolean; full?: boolean }) {
  return (
    <div className={`map-canvas ${full ? "h-full" : ""}`}>
      <svg
        className="map-art"
        viewBox="0 0 390 300"
        preserveAspectRatio="xMidYMid slice"
        aria-hidden="true"
      >
        <rect width="390" height="300" fill="#E9EEF2" />
        <g className="map-buildings">
          <path d="M-15 8h95l18 47-36 34H-15z" />
          <path d="M111-8h73l20 51-35 31-69-16z" />
          <path d="M260-12h145v68l-53 21-81-22z" />
          <path d="M-18 186l76-28 65 51-12 102H-18z" />
          <path d="M137 198l74-28 58 56-19 85H140z" />
          <path d="M292 171l109-18v158H279l-10-79z" />
        </g>
        <g className="map-minor-roads">
          <path d="M-10 48C60 71 91 98 136 142S230 224 400 256" />
          <path d="M43-10c13 60 15 117 1 174S24 259 20 310" />
          <path d="M278-10c-26 52-38 107-25 158s52 94 88 162" />
          <path d="M113-10c1 46 27 72 54 94s58 41 77 73" />
          <path d="M-10 228c75-4 125-23 172-54s94-67 238-89" />
        </g>
        <g className="map-major-road-casing">
          <path d="M-20 177C70 158 137 143 205 130S320 97 410 45" />
          <path d="M77 320C112 240 142 183 182 131S260 58 323-20" />
        </g>
        <g className="map-major-roads">
          <path d="M-20 177C70 158 137 143 205 130S320 97 410 45" />
          <path d="M77 320C112 240 142 183 182 131S260 58 323-20" />
        </g>
        <g className="map-road-lines">
          <path d="M-20 177C70 158 137 143 205 130S320 97 410 45" />
          <path d="M77 320C112 240 142 183 182 131S260 58 323-20" />
        </g>
        <path
          className="map-water"
          d="M352-10c-28 49-24 89 1 124s30 72 14 113-19 62-9 83h48V-10z"
        />
        <g className="map-parks">
          <path d="M216 16c26-17 62-8 74 16s-1 53-27 65-57 3-69-21 0-46 22-60z" />
          <circle cx="239" cy="54" r="19" />
        </g>
        <g className="map-pois">
          <circle cx="120" cy="118" r="3" />
          <circle cx="292" cy="129" r="3" />
          <circle cx="94" cy="236" r="3" />
          <circle cx="329" cy="211" r="3" />
        </g>
        {route && (
          <>
            <path
              className="map-route-shadow"
              d="M143 210C151 187 157 163 181 137C207 109 241 111 267 92C287 77 301 61 315 45"
            />
            <path
              className="map-route-path"
              d="M143 210C151 187 157 163 181 137C207 109 241 111 267 92C287 77 301 61 315 45"
            />
          </>
        )}
        <g className="map-copy">
          <text x="16" y="154" transform="rotate(-10 16 154)">
            MANILA SOUTH ROAD
          </text>
          <text x="112" y="269" transform="rotate(-63 112 269)">
            SANTA ROSA-TAGAYTAY ROAD
          </text>
          <text x="217" y="52" className="park-title">
            SANTA ROSA
          </text>
          <text x="226" y="64" className="park-title">
            PLAZA
          </text>
          <text x="22" y="104" className="place-title">
            BIÃ‘AN
          </text>
          <text x="282" y="151" className="place-title">
            LAGUNA
          </text>
          <text x="289" y="161" className="place-title">
            BEL AIR
          </text>
          <text x="280" y="235" className="place-title">
            BALIBAGO
          </text>
          <text x="38" y="246" className="place-title">
            TAGAPO
          </text>
        </g>
      </svg>
      {route && (
        <div className="map-route-chip">
          <BusFront size={13} />
          <span>42 min</span>
        </div>
      )}
      <div className="current-marker">
        <span>
          <Navigation size={14} fill="white" />
        </span>
      </div>
      {route && (
        <div className="destination-marker">
          <MapPin size={21} fill={navy} />
        </div>
      )}
    </div>
  );
}

const recents = [
  { name: "SM City Santa Rosa", meta: "National Highway, Santa Rosa", Icon: Star },
  { name: "Calamba Crossing", meta: "Real Road, Calamba City", Icon: Clock3 },
];

function HomeScreen() {
  const navigate = useNavigate();
  const fullName = formatName(localStorage.getItem("jeepfare-full-name") || "Juan Miguel");
  const initials = fullName
    .split(" ")
    .slice(0, 2)
    .map((part) => part[0])
    .join("");
  return (
    <div className="screen home-screen">
      <StatusBar light />
      <div className="screen-scroll with-nav home-scroll">
        <div className="home-hero">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="avatar">{initials}</div>
              <div>
                <p className="home-greeting">Magandang umaga,</p>
                <p className="home-user-name">{fullName}</p>
              </div>
            </div>
            <button className="home-notification">
              <Bell size={19} />
              <i />
            </button>
          </div>
          <h1 className="home-title">
            Where are you going <span>today?</span>
          </h1>
          <button className="location-row" onClick={() => navigate("/map")}>
            <span className="gps-dot">
              <LocateFixed size={16} />
            </span>
            <span>
              <small>YOUR CURRENT LOCATION</small>
              <strong>Balibago Complex, Santa Rosa</strong>
            </span>
            <span className="location-live">LIVE</span>
            <ChevronRight size={16} className="text-blue-200" />
          </button>
          <button className="destination-search" onClick={() => navigate("/destination")}>
            <span className="search-icon-wrap">
              <Search size={19} />
            </span>
            <span>
              <small>DESTINATION</small>
              <strong>Where do you want to go?</strong>
            </span>
            <ArrowRight size={18} className="ml-auto" />
          </button>
        </div>
        <div className="home-map">
          <MapCanvas />
          <button className="map-expand" onClick={() => navigate("/map")}>
            <MapIcon size={17} /> Expand map
          </button>
        </div>
        <section className="px-5 mt-4 pb-5">
          <div className="section-title">
            <h2>Recent destinations</h2>
            <span />
          </div>
          <div className="mt-2">
            {recents.map(({ name, meta, Icon }) => (
              <button key={name} className="recent-row" onClick={() => navigate("/destination")}>
                <span>
                  <Icon size={17} />
                </span>
                <div>
                  <strong>{name}</strong>
                  <small>{meta}</small>
                </div>
                <ChevronRight size={17} className="ml-auto" />
              </button>
            ))}
          </div>
        </section>
      </div>
      <BottomNav />
    </div>
  );
}

type Place = { place_id: number; name?: string; display_name: string; lat: string; lon: string };

function DestinationScreen() {
  const navigate = useNavigate();
  const [origin, setOrigin] = useState<Place | null>(() => { const v=sessionStorage.getItem("jeepfare-origin"); return v ? JSON.parse(v) as Place : null; });
  const [destination, setDestination] = useState<Place | null>(() => { const v=sessionStorage.getItem("jeepfare-destination"); return v ? JSON.parse(v) as Place : null; });
  const [activeField, setActiveField] = useState<"origin" | "destination">("origin");
  const [query, setQuery] = useState("");
  const [places, setPlaces] = useState<Place[]>([]);
  const [searching, setSearching] = useState(false);
  const [error, setError] = useState("");
  useEffect(() => {
    if (query.trim().length < 3) { setPlaces([]); setError(""); return; }
    const controller = new AbortController();
    const timer = window.setTimeout(async () => {
      setSearching(true); setError("");
      try {
        const response = await fetch(`https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&countrycodes=ph&q=${encodeURIComponent(`${query.trim()}, Laguna, Philippines`)}`, { signal: controller.signal, headers: { Accept: "application/json" } });
        if (!response.ok) throw new Error("Place search is temporarily unavailable. Please try again.");
        setPlaces(await response.json() as Place[]);
      } catch (e) { if (!controller.signal.aborted) setError(e instanceof Error ? e.message : "Place search failed."); }
      finally { if (!controller.signal.aborted) setSearching(false); }
    }, 1000);
    return () => { clearTimeout(timer); controller.abort(); };
  }, [query]);
  function choosePlace(place: Place) {
    if (activeField === "origin") { setOrigin(place); sessionStorage.setItem("jeepfare-origin", JSON.stringify(place)); setActiveField("destination"); }
    else { setDestination(place); sessionStorage.setItem("jeepfare-destination", JSON.stringify(place)); }
    setQuery(""); setPlaces([]);
  }
  function swap() {
    setOrigin(destination); setDestination(origin);
    if (destination) sessionStorage.setItem("jeepfare-origin", JSON.stringify(destination)); else sessionStorage.removeItem("jeepfare-origin");
    if (origin) sessionStorage.setItem("jeepfare-destination", JSON.stringify(origin)); else sessionStorage.removeItem("jeepfare-destination");
  }
  function saveTripSearch() {
    if (!origin || !destination) return;
    const key = "jeepfare-trip-history";
    const existing = JSON.parse(localStorage.getItem(key) || "[]") as TripHistoryItem[];
    const sameTrip = existing.find((item) => item.from === origin.display_name && item.to === destination.display_name);
    const item: TripHistoryItem = sameTrip ? { ...sameTrip, searchedAt: new Date().toISOString() } : { id: crypto.randomUUID(), from: origin.display_name, to: destination.display_name, searchedAt: new Date().toISOString(), saved: false };
    localStorage.setItem(key, JSON.stringify([item, ...existing.filter((trip) => trip.id !== item.id)]));
    navigate("/routes");
  }
  return <div className="screen destination-screen"><StatusBar light />
    <div className="destination-hero"><button className="destination-back" onClick={() => navigate(-1)} aria-label="Go back"><ArrowLeft size={20}/></button><span className="destination-step">PLAN A JEEPNEY RIDE</span><h1>Plan your<br/>trip.</h1><p>Choose your starting point and destination.</p><div className="laguna-coverage"><MapPin size={14}/><div><strong>OpenStreetMap search</strong><small>Search Laguna and nearby places</small></div></div></div>
    <div className="destination-content"><div className="trip-search-card trip-planner-card"><div className="trip-dots"><i/><span/><i/></div><div className="flex-1">
      <button className={`trip-input ${activeField === "origin" ? "trip-input-active" : ""}`} onClick={() => {setActiveField("origin");setQuery("");}}><span className="trip-field-copy"><small>CHOOSE START LOCATION</small><strong>{origin?.display_name || "Search for starting point"}</strong></span><Crosshair size={16}/></button><div className="h-px bg-slate-100"/>
      <button className={`trip-input ${activeField === "destination" ? "trip-input-active" : ""}`} onClick={() => {setActiveField("destination");setQuery("");}}><span className="trip-field-copy"><small>CHOOSE DESTINATION</small><strong>{destination?.display_name || "Search for destination"}</strong></span><MapPin size={16}/></button>
    </div></div><button className="swap-places" onClick={swap} aria-label="Swap start and destination"><ArrowRight size={17}/></button>
      <div className="place-search-input"><Search size={18}/><input value={query} onChange={e=>setQuery(e.target.value)} placeholder={`Search ${activeField === "origin" ? "starting point" : "destination"}`}/><small>OSM</small></div>
      <div className="pick-map"><span><MapIcon size={18}/></span><div><strong>OpenStreetMap ? Nominatim</strong><small>Public search service with usage limits</small></div></div>
      <div className="section-title mt-5"><h2>{searching ? "Searching places?" : query ? "Search results" : "Your trip"}</h2></div><div className="mt-3">
      {error && <p className="planner-note error-note">{error}</p>}{query.trim().length > 0 && query.trim().length < 3 && <p className="planner-note">Enter at least 3 characters to search.</p>}
      {places.map(place=><button key={place.place_id} className="place-result" onClick={()=>choosePlace(place)}><span><MapPin size={18}/></span><div><strong>{place.name || place.display_name.split(",")[0]}</strong><small>{place.display_name}</small></div><ChevronRight size={17}/></button>)}
      {!query && <p className="planner-note">{origin ? `Start: ${origin.display_name}` : "Choose a starting point first."}{destination ? ` ? Destination: ${destination.display_name}` : ""}</p>}</div>
      <button className="primary-button mt-5" disabled={!origin || !destination} onClick={saveTripSearch}>Find routes <ArrowRight size={19}/></button><p className="planner-note">Nominatim is a public service. Please avoid repeated or automated searches.</p>
    </div></div>;
}

function GpsMapScreen() {
  const navigate = useNavigate();
  return (
    <div className="screen">
      <StatusBar />
      <div className="absolute inset-x-0 top-7 bottom-0">
        <MapCanvas full route />
      </div>
      <div className="absolute top-12 left-4 right-4 flex gap-3">
        <button className="icon-button bg-white shadow-md" onClick={() => navigate(-1)}>
          <ArrowLeft size={21} />
        </button>
        <button className="map-search-card" onClick={() => navigate("/destination")}>
          <Search size={18} />
          <span>Search a place</span>
        </button>
      </div>
      <div className="absolute right-4 bottom-[265px] flex flex-col gap-2">
        <button className="map-round">
          <Plus size={20} />
        </button>
        <button className="map-round text-lg">âˆ’</button>
        <button className="map-round mt-1 text-[#1677FF]">
          <LocateFixed size={20} />
        </button>
      </div>
      <div className="map-bottom-sheet">
        <div className="sheet-handle" />
        <span className="eyebrow">YOUR LOCATION</span>
        <h2 className="text-xl font-extrabold text-[#082B55] mt-1">Balibago Complex, Santa Rosa</h2>
        <p className="text-sm text-slate-400 mt-1">National Highway, Laguna</p>
        <button className="primary-button mt-5" onClick={() => navigate("/destination")}>
          Set as starting point <ArrowRight size={19} />
        </button>
      </div>
    </div>
  );
}

function RoutesScreen() {
  const navigate = useNavigate();
  const [origin] = useState<Place | null>(() => { const v=sessionStorage.getItem("jeepfare-origin"); return v ? JSON.parse(v) as Place : null; });
  const [destination] = useState<Place | null>(() => { const v=sessionStorage.getItem("jeepfare-destination"); return v ? JSON.parse(v) as Place : null; });
  return <div className="screen bg-[#F5F8FC]"><StatusBar/><Header title="Laguna routes"/><div className="routes-map"><MapCanvas/><div className="trip-float"><div><small>FROM</small><strong>{origin?.display_name || "Choose a starting point"}</strong></div><span/><div><small>TO</small><strong>{destination?.display_name || "Choose a destination"}</strong></div></div></div><div className="route-sheet"><div className="sheet-handle"/><div className="route-empty"><span><BusFront size={27}/></span><h2>No routes available yet</h2><p>{origin && destination ? "There are no active jeepney routes matching these places. Route data needs to be added by an administrator." : "Choose an origin and destination to look for matching routes."}</p><p className="planner-note">This app has no configured Supabase connection or route data, so no jeepney routes can be confirmed.</p><button className="primary-button mt-5" onClick={()=>navigate("/destination")}>Edit trip <ArrowRight size={18}/></button></div></div><BottomNav/></div>;
}

function FareScreen() {
  const navigate = useNavigate();
  const [category, setCategory] = useState("Regular");
  const config = JSON.parse(localStorage.getItem("jeepfare-fare-config") || "{\"Regular\":45,\"Student\":40,\"Senior Citizen\":null,\"PWD\":null}") as Record<string, number | null>;
  const origin = sessionStorage.getItem("jeepfare-origin"); const destination = sessionStorage.getItem("jeepfare-destination");
  return <div className="screen bg-[#F5F8FC]"><StatusBar/><Header title="Fare estimate"/><div className="screen-scroll pb-7"><div className="px-5"><div className="fare-hero"><div className="fare-icon"><WalletCards size={25}/></div><span>ILLUSTRATIVE ESTIMATED FARE</span><h1>{config[category] == null ? "?" : `?${Number(config[category]).toFixed(2)}`}</h1><p>{category} ? one way</p><div className="fare-range"><ShieldCheck size={15}/>Sample value only ? not an official fare</div></div>
    <div className="journey-card"><div className="flex-1"><div><small>STARTING POINT</small><strong>{origin ? (JSON.parse(origin) as Place).display_name : "Not selected"}</strong></div><div className="my-4 h-px bg-slate-100"/><div><small>DESTINATION</small><strong>{destination ? (JSON.parse(destination) as Place).display_name : "Not selected"}</strong></div></div></div>
    <div className="planner-note">Route, distance, and travel time are unavailable until real route data and a route selection are configured.</div>
    <div className="section-title mt-6"><h2>Passenger category</h2></div><p className="text-xs text-slate-400 mt-1">Sample configurable values, stored in this browser</p><div className="discount-grid mt-3">{[["Regular",User],["Student",Gift],["Senior Citizen",Heart],["PWD",Users]].map(([label,Icon])=><button key={label as string} onClick={()=>setCategory(label as string)} className={category===label?"selected":""}><Icon size={19}/><span>{label as string}</span>{category===label&&<i><Check size={11}/></i>}</button>)}</div>
    <div className="planner-note mt-4">Sample configuration: Regular ?45, Student ?40. Senior Citizen and PWD values are unset. An administrator can update values in localStorage under jeepfare-fare-config; this is not connected to a secure admin system or Supabase.</div><button className="primary-button mt-5" onClick={()=>navigate("/destination")}>Plan a trip <ArrowRight size={19}/></button></div></div></div>;
}

function SummaryScreen() {
  const navigate = useNavigate();
  return <div className="screen bg-[#F5F8FC]"><StatusBar/><Header title="Trip summary"/><div className="screen-scroll pb-7 px-5"><div className="route-empty mt-6"><span><BusFront size={27}/></span><h2>No selected route</h2><p>Select a route backed by active Supabase route data before viewing a trip summary.</p><button className="primary-button mt-5" onClick={()=>navigate("/destination")}>Plan a trip <ArrowRight size={18}/></button></div></div></div>;
}

type TripHistoryItem = { id: string; from: string; to: string; searchedAt: string; saved: boolean };

function getTripHistory(): TripHistoryItem[] {
  try { return JSON.parse(localStorage.getItem("jeepfare-trip-history") || "[]") as TripHistoryItem[]; }
  catch { return []; }
}

function HistoryScreen() {
  const navigate = useNavigate();
  const [items, setItems] = useState<TripHistoryItem[]>(getTripHistory);
  const [filter, setFilter] = useState<"All trips" | "This week" | "Saved">("All trips");
  const [query, setQuery] = useState("");
  const [searchOpen, setSearchOpen] = useState(false);
  const fullName = localStorage.getItem("jeepfare-full-name") || "Guest commuter";
  function updateItems(next: TripHistoryItem[]) { setItems(next); localStorage.setItem("jeepfare-trip-history", JSON.stringify(next)); }
  const weekAgo = Date.now() - 7 * 24 * 60 * 60 * 1000;
  const visibleItems = items.filter((item) => (filter === "Saved" ? item.saved : filter === "This week" ? new Date(item.searchedAt).getTime() >= weekAgo : true) && `${item.from} ${item.to}`.toLowerCase().includes(query.trim().toLowerCase()));
  return (
    <div className="screen bg-[#F5F8FC]">
      <StatusBar />
      <div className="px-5 pt-3 flex items-center justify-between">
        <div><p className="eyebrow">YOUR JOURNEYS · {formatName(fullName)}</p><h1 className="text-2xl font-extrabold text-[#082B55]">Trip history</h1></div>
        <button className="icon-button bg-white" aria-label="Search trip history" onClick={() => setSearchOpen(!searchOpen)}><Search size={19} /></button>
      </div>
      <div className="screen-scroll with-nav px-5 pt-5">
        {searchOpen && <input className="history-search" autoFocus placeholder="Search places in your history" value={query} onChange={(event) => setQuery(event.target.value)} />}
        <div className="history-summary"><div><span>{items.length}</span><small>Trips searched</small></div><div><span>₱{(items.length * 30).toFixed(0)}</span><small>Estimated fares · sample</small></div></div>
        <div className="history-filters">{(["All trips", "This week", "Saved"] as const).map((tab) => <button key={tab} className={filter === tab ? "active" : ""} onClick={() => setFilter(tab)}>{tab}</button>)}</div>
        <div className="section-title mt-4"><h2>Recent trips</h2><span className="history-count">{visibleItems.length} trips</span></div>
        <div className="mt-2">
          {visibleItems.map((item) => {
            const date = new Date(item.searchedAt);
            const dateLabel = date.toDateString() === new Date().toDateString() ? "TODAY" : date.toLocaleDateString(undefined, { month: "short", day: "numeric", year: "numeric" }).toUpperCase();
            return <div key={item.id}><p className="history-date">{dateLabel}</p><div className="history-card"><div className="history-icon"><BusFront size={19} /></div><button className="flex-1 history-route-button" onClick={() => navigate("/routes")}><strong>{item.from.split(",")[0]} <ArrowRight size={13} /> {item.to.split(",")[0]}</strong><span><Clock3 size={12} /> {date.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" })} · Searched</span></button><button className={`history-save ${item.saved ? "saved" : ""}`} aria-label={item.saved ? "Remove saved trip" : "Save trip"} onClick={() => updateItems(items.map((trip) => trip.id === item.id ? { ...trip, saved: !trip.saved } : trip))}><Star size={16} fill={item.saved ? "currentColor" : "none"}/></button></div></div>;
          })}
          {visibleItems.length === 0 && <div className="history-empty"><HistoryIcon size={25}/><strong>{items.length ? "No matching searches" : "Your trip searches will appear here"}</strong><span>Search for a starting point and destination to build your history.</span><button onClick={() => navigate("/destination")}>Plan a trip <ArrowRight size={15}/></button></div>}
        </div>
      </div>
      <BottomNav />
    </div>
  );
}
function ProfileScreen() {
  const [notifications, setNotifications] = useState(true);
  const fullName = localStorage.getItem("jeepfare-full-name") || "Juan Miguel Dela Cruz";
  const initials = fullName.trim().split(/\s+/).slice(0, 2).map((part) => part[0]).join("").toUpperCase();
  return (
    <div className="screen profile-reference-screen profile-settings-screen">
      <StatusBar />
      <div className="profile-settings-header">
        <h1>Profile</h1>
        <button className="icon-button bg-white" aria-label="Settings"><Settings size={18} /></button>
      </div>
      <div className="screen-scroll with-nav profile-settings-content">
        <div className="profile-card">
          <button className="profile-avatar" onClick={() => window.location.assign("/profile-setup")} aria-label="Edit profile">{initials}<span><Edit3 size={12} /></span></button>
          <div className="profile-user-copy"><h2>{fullName}</h2><p>juan.miguel@email.com</p><span>JeepFare commuter</span></div>
        </div>
        <div className="profile-stats">
          <div>
            <strong>28</strong>
            <small>Total trips</small>
          </div>
          <div>
            <strong>â‚±412</strong>
            <small>Fares tracked</small>
          </div>
          <div>
            <strong>4.9</strong>
            <small>App rating</small>
          </div>
        </div>
        <p className="settings-label">PREFERENCES</p>
        <div className="settings-card">
          <SettingsRow Icon={Tag} label="Default passenger" value="Regular" />
          <SettingsRow
            Icon={Bell}
            label="Notifications"
            toggle={notifications}
            onToggle={() => setNotifications(!notifications)}
          />
          <SettingsRow Icon={MapIcon} label="Saved places" value="2 places" />
        </div>
        <p className="settings-label">SUPPORT</p>
        <div className="settings-card">
          <SettingsRow Icon={HelpCircle} label="Help center" />
          <SettingsRow Icon={Star} label="Rate JeepFare" />
          <SettingsRow Icon={ShieldCheck} label="Privacy & terms" />
        </div>
        <button className="logout-button" onClick={() => { localStorage.setItem("jeepfare-logged-out", "true"); window.location.assign("/onboarding"); }}>
          <LogOut size={18} /> Log out
        </button>
        <p className="text-center text-[10px] text-slate-300 mt-4">
          JeepFare v1.0.0 â€¢ Made in the Philippines
        </p>
      </div>
      <BottomNav />
    </div>
  );
}

function SettingsRow({
  Icon,
  label,
  value,
  toggle,
  onToggle,
}: {
  Icon: typeof Settings;
  label: string;
  value?: string;
  toggle?: boolean;
  onToggle?: () => void;
}) {
  return (
    <button className="settings-row" onClick={onToggle}>
      <span>
        <Icon size={17} />
      </span>
      <strong>{label}</strong>
      {onToggle ? (
        <i className={`toggle ${toggle ? "on" : ""}`}>
          <b />
        </i>
      ) : (
        <>
          <small>{value}</small>
          <ChevronRight size={16} />
        </>
      )}
    </button>
  );
}

function NotFound() {
  return (
    <div className="screen bg-white flex items-center justify-center">
      <Link className="primary-button mx-5" to="/home">
        Return home
      </Link>
    </div>
  );
}

export const router = createBrowserRouter([
  {
    path: "/",
    Component: AppShell,
    children: [
      { index: true, Component: SplashScreen },
      { path: "onboarding", Component: OnboardingScreen },
      { path: "profile-setup", Component: ProfileSetupScreen },
      { path: "home", Component: HomeScreen },
      { path: "destination", Component: DestinationScreen },
      { path: "map", Component: GpsMapScreen },
      { path: "routes", Component: RoutesScreen },
      { path: "fare", Component: FareScreen },
      { path: "summary", Component: SummaryScreen },
      { path: "history", Component: HistoryScreen },
      { path: "profile", Component: ProfileScreen },
      { path: "*", Component: NotFound },
    ],
  },
]);
