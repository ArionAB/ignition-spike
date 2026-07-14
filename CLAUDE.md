# CLAUDE.md — Racing Game 2D (working title)

## Ce construim

Kart racer 2D top-down pentru mobile (Android + iOS), în spiritul Beach Buggy Racing / Crash Team Racing / Micro Machines. Arcade, colorat, curse scurte de 2-3 minute, power-ups haotice, drift satisfăcător. Party game, nu simulator.

- **Engine:** Godot 4.x (GDScript)
- **Perspectivă:** top-down 2D
- **Target:** mobile-first, 60fps constant pe device-uri mid-range
- **Dezvoltator:** web developer solo, primul proiect de gamedev — explică conceptele specifice de gamedev când apar (fizică, game loop, tweens), nu presupune experiență anterioară cu Godot

## Principii de design (din research — acestea decid orice trade-off)

1. **Drift-ul e nucleul fun-ului.** Modelul CTR: drift-ul încarcă un boost pe care îl declanșezi cu timing — cu cât mai târziu, cu atât mai puternic; prea târziu = backfire (pierzi boost-ul). Boost-urile se pot înlănțui (chaining) pentru flow la viteză mare. Risc/recompensă + skill ceiling înalt, floor jos.
2. **Rubber-banding pe items, nu pe viteza AI.** Cine e în spate primește items puternice (rachetă teleghidată, mega-boost); liderul primește doar items defensive slabe (scut, banană). AI-ul NU trișează vizibil la viteză — jucătorii detectează și urăsc asta (critică recurentă la Beach Buggy Racing).
3. **Accesibil în 10 secunde, adânc în 10 ore.** Oricine termină o cursă din prima; masteria vine din drift chains, scurtături și managementul items.
4. **Curse scurte, sesiuni scurte.** 2-3 laps, 2-3 minute. Mobile = burst play. Fără sisteme care blochează jocul (fără tickets/energie).
5. **Juice peste tot.** Screen shake la impact, particule la drift, skid marks, pitch de motor variabil, squash & stretch. Feedback-ul vizual/audio e feature, nu polish opțional.
6. **Track design cu alternanțe.** Drepte + viraje în mix echilibrat, scurtături riscante, boost pads. Virajele sunt oportunități de catch-up și de drift.

## Mecanici core (MVP)

- Fizică arcade top-down: accelerație, grip lateral redus la drift, drag. `CharacterBody2D` cu fizică custom în `_physics_process` (NU RigidBody2D — control direct e mai ușor de tunat pentru arcade feel)
- Drift + boost cu timing (3 niveluri de boost per drift, model CTR)
- 6-8 power-ups la lansare: boost, proiectil înainte, proiectil teleghidat (doar pozițiile din spate), obstacol aruncat în spate, scut, lightning/încetinire globală (doar ultimele poziții)
- Item boxes pe traseu, distribuție ponderată după poziție (rubber-banding)
- 4-6 AI opponents cu waypoint following + variație de linie
- Lap system, poziții live, countdown start cu rocket-start bonus
- Touch controls: stânga/dreapta pe jumătăți de ecran, auto-accelerate (standardul mobile — vezi TouchDrive/Asphalt), buton separat pentru drift și item. Butoane mari, dead zones mici, sensibilitate configurabilă

## Post-MVP (nu implementa fără să fie cerut)

Multiplayer, garaj/upgrade-uri, mai multe cupe, gyro/tilt controls, monetizare.

## Arhitectură Godot

```
res://
  scenes/
    main_menu/
    race/            # Race.tscn — orchestrează o cursă
    karts/           # Kart.tscn (player + AI folosesc aceeași scenă, controller separat)
    tracks/          # un .tscn per traseu, TileMap + Path2D pentru waypoints
    powerups/        # o scenă per power-up
    ui/              # HUD, touch controls, results
  scripts/
    autoload/        # GameState.gd, AudioManager.gd (singletons)
  assets/            # sprites, audio, fonts
```

- **Separă fizica de input:** `Kart.gd` primește comenzi (steer, accelerate, drift) de la un `Controller` — `PlayerController` (touch) sau `AIController` (waypoints). Aceeași mașină, creiere diferite.
- **Signals pentru evenimente de joc** (lap_completed, item_collected, race_finished) — nu polling, nu referințe hard-coded între scene.
- **Power-ups ca resurse + scene:** un `PowerupData` (Resource) pentru definiție, o scenă pentru efect/vizual. Adăugarea unui power-up nou = un fișier nou, zero modificări în cod existent.
- **Tuning în export vars:** toți parametrii de feel (grip, drift_threshold, boost_force, timing windows) ca `@export` — tunabili din editor fără cod. Feel-ul se găsește prin iterare, nu prin calcul.

## Convenții

- GDScript cu static typing (`var speed: float = 0.0`) — erori la compile-time, autocomplete mai bun
- snake_case pentru fișiere/funcții/variabile, PascalCase pentru clase/noduri/scene
- O scenă = o responsabilitate; scene mici, compozabile
- Commit-uri mici și dese; `.gitignore` pentru `.godot/`

## Constrângeri mobile

- 60fps pe mid-range Android — profilează devreme, nu la final
- Texturi comprimate (ETC2/ASTC), atlas-uri pentru sprites
- Fără shadere scumpe fullscreen; particule cu limită de count
- Testează pe device fizic de la primul prototip — feel-ul de touch nu se poate evalua în editor
- Build size țintă: sub 100MB

## Definiția lui "fun" pentru verificare

La fiecare milestone, testul e: *e satisfăcător să faci un lap fără adversari?* Dacă drift-ul singur nu e fun, restul nu salvează jocul. Întâi feel, apoi content.
