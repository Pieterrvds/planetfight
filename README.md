# Planet Fight

A quick low-poly 3D game for phones, made with [Godot 4.7](https://godotengine.org).
Realities are colliding and only one planet survives. A match takes three minutes.
It is the fast little brother of [Planet War](https://github.com/Pieterrvds/planetwar).

![Planet Fight](docs/screenshot.png)

## Playing

- **Energy** fills up by itself, up to 10. Everything costs energy.
- Tap a building card, then tap a yellow ring. Your people walk over and build it.
- **Drag from FIRE** to a spot on the enemy planet and let go. Every loaded cannon shoots there.
- A shot on a building knocks it out until it is repaired. A shot on the ground costs the planet health.
- Red rings show where enemy shots will land. Tap **Shield**, then tap that spot.
- **The Rift** opens halfway. Aim at its crystal: whoever lands the last hit gets one **super shot**.
- In the **last minute** energy, building, repairs and reloading go twice as fast. Shots do not, so you can still block them.
- **Swipe** to turn your planet, **pinch** to zoom (mouse: drag and scroll wheel).
- After three minutes the healthiest planet wins. If it is a tie, the next hit on the ground decides.

| Card | Energy | What it does |
|---|---|---|
| House | 2 | 2 more people, who build and repair |
| Solar | 4 | Energy fills up faster |
| Cannon | 5 | One more shot each time you fire. A shot costs 1 energy, reloading takes 8 seconds |
| Shield | 2 | Stops the next 2 shots on that spot, for a few seconds |

## Opening the project

1. Download Godot 4.7 (standard version) from [godotengine.org](https://godotengine.org/download).
2. Choose **Import** and select `project.godot`.
3. Press **F5** to play.

## Where to find things

| File | Contents |
|---|---|
| `scripts/balance.gd` | All costs, speeds, damage, the clock and bot difficulty. Start here to tune the game |
| `scripts/planet.gd`, `building.gd`, `shield.gd` | The rules of a planet |
| `scripts/rift.gd` | The rift, its crystal and the super shot |
| `scripts/bot.gd` | The computer opponent |
| `scripts/main.gd` | The clock, touch controls, aiming and the camera |
| `scripts/hud.gd`, `energy_bar.gd` | Buttons, energy and menus |
| `scripts/reality.gd`, `models.gd`, `planet_terrain.gd` | Colours, models and ground |

## Tests and web version

```bash
godot --headless --path . -s tests/rules_test.gd
godot --headless --path . -s tests/restart_test.gd
godot --headless --path . -s tests/balance_test.gd
mkdir -p build/web && godot --headless --path . --export-release Web build/web/index.html
```

The balance test plays 88 whole matches with a quick, a casual and an idle player.
Add `-- quick`, `-- casual` or `-- idle` to run just one of them.

The font is Lilita One, under the SIL Open Font License (`fonts/OFL.txt`).
