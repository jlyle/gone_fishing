# Slack Line

A cozy bank-fishing game for Android, built with Godot 4.4+.

## Run it

1. Open Godot 4.4 or newer → **Import** → pick this folder's `project.godot`.
2. Press **F5**. On desktop the mouse acts as your finger.

## How to play

- **Swipe up** on the water to cast. A longer swipe casts farther and gives a slightly better chance at bigger fish.
- **Wait** while it nibbles. Tapping too early spooks the fish.
- **Tap** when you see "BITE!" to set the hook.
- **Hold** to reel. Let go when the tension bar turns red. Tension at 100% snaps the line.
- **Keep** a fish to sell it, or **Release** it. Either way it goes in the journal.

## Layout

```
data/            species.json, baits.json, spots.json  ← tune the game here
scripts/
  autoload/game_state.gd   money, bait, spots, journal, clock, save/load
  fish_picker.gd           which fish bites (bait × time of day × rarity)
  ui.gd                    helpers for building placeholder UI in code
scenes/
  title/  map/  shop/  journal/
  fishing/fishing.gd       the core loop (state machine)
  ui/catch_card.gd         the catch pop-up
```

The screens build their UI in code so the skeleton has no art dependencies.
Replace them with editor-built scenes and a Theme when you add real art.

## Android export

1. Install the Android SDK and JDK 17, then set their paths in Editor Settings → Export → Android.
2. Project → Export → Add **Android**.
3. Under **Resources → Filters to export non-resource files**, add `data/*.json`.
   **Without this, the APK ships with no fish data.**
4. Under **Permissions**, tick **Vibrate** for the bite buzz.
5. For testing, use a debug keystore. You'll need a release keystore before uploading to Google Play.

## Next steps

- [ ] Real art: water, bobber sprite, fish illustrations for the catch card and journal
- [ ] Sound: plop, reel click, splash, ambient frogs and birds
- [ ] Rods in the shop (raise the tension limit)
- [ ] A reward for releasing fish
- [ ] Tune `fight`, `REEL_SPEED` and the tension rates in `fishing.gd`
