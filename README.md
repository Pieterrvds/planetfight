# Planet Fight

A quick low-poly 3D game for phones, made with [Godot 4.7](https://godotengine.org).
Realities are colliding and only one planet survives. A match takes three minutes.
It is the fast little brother of [Planet War](https://github.com/Pieterrvds/planetwar).

![Planet Fight](docs/screenshot.png)

## Playing

- Pick one of three opponents, from easy to hard. Each has its own planet, its own rockets and its own way to play.
- **Energy** fills up by itself, up to 10. Everything costs energy.
- Tap a building card, then tap a yellow ring. Your people walk over and build it.
- **Drag from FIRE** to a spot on the enemy planet and let go. Every loaded cannon shoots there.
- A shot on a building knocks it out until it is repaired. A shot on the ground costs the planet health.
- Red rings show where enemy shots will land. Tap **Shield**, then tap that spot.
- **The Rift** opens halfway. Aim at its crystal: whoever lands the last hit gets one **super shot**.
- In the **last minute** energy, building, repairs and reloading go twice as fast. Shots do not, so you can still block them.
- **Swipe** to turn your planet, **pinch** to zoom (mouse: drag and scroll wheel).
- The two buttons on the left turn the music and the sound on and off. On Android the phone vibrates too.
- After three minutes the healthiest planet wins. If it is a tie, the next hit on the ground decides.

| Card | Energy | What it does |
|---|---|---|
| House | 2 | 2 more people, who build and repair |
| Solar | 4 | Energy fills up faster |
| Cannon | 5 | One more shot each time you fire. A shot costs 1 energy, reloading takes 8 seconds |
| Shield | 2 | Stops the next 2 shots on that spot, for a few seconds |

| Opponent | Stars | How they play |
|---|---|---|
| Old Barnacle | 1 | Defender. Shields a lot and takes it slow |
| Captain Blaze | 2 | Attacker. Many cannons, hardly ever a shield |
| Lucky Quill | 3 | Gambler. Fast, saves up for big volleys and always goes for the crystal |

They follow the same rules as you and get no extra energy.

## Opening the project

1. Download Godot 4.7 (standard version) from [godotengine.org](https://godotengine.org/download).
2. Choose **Import** and select `project.godot`.
3. Press **F5** to play.

## Where to find things

| File | Contents |
|---|---|
| `scripts/balance.gd` | All costs, speeds, damage and the clock. Start here to tune the game |
| `scripts/planet.gd`, `building.gd`, `shield.gd` | The rules of a planet |
| `scripts/rift.gd` | The rift, its crystal and the super shot |
| `scripts/opponents.gd` | The three opponents: their character, difficulty and what they say |
| `scripts/bot.gd` | How the computer decides |
| `scripts/main.gd` | The clock, touch controls, aiming and the camera |
| `scripts/hud.gd`, `energy_bar.gd` | Buttons, energy and menus |
| `scripts/reality.gd`, `planet_terrain.gd` | Colours of each world and the ground |
| `scripts/models.gd`, `people_models.gd`, `rocket_models.gd`, `model_kit.gd` | Buildings, people and rockets, all made in code |
| `scripts/shot.gd`, `effects.gd` | Rockets in flight, smoke and explosions |
| `scripts/sound.gd` | Sound, music and vibration, and how much may sound at once |

## Tests and web version

```bash
godot --headless --path . -s tests/rules_test.gd
godot --headless --path . -s tests/restart_test.gd
godot --headless --path . -s tests/sound_test.gd
godot --headless --path . -s tests/balance_test.gd
mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
```

The balance test plays 252 whole matches: a quick, a casual and an idle player against each opponent.
Add `-- quick 2` to run one style against one opponent. That way you can run several at the same time.

The people, sounds and music come from Planet War. Its `tools` folder has the scripts that make the sounds.

The font is Lilita One, under the SIL Open Font License (`fonts/OFL.txt`).
