BASTION (version {VERSION}, commit {COMMIT})

Run {EXE}. No Godot installation is needed.

Command-line options (optional):
  --seed=N      map / match seed
  --quick       skip the title menu
  --reveal      disable fog of war (observer)
  --ai-vs-ai    watch two AI commanders play

Replacing graphics and audio:
  Put your own files in the custom/ folder next to {EXE}:
    custom/graphics/icons/<unit or building>.png   (PNG)
    custom/audio/sfx/<sound>.ogg or .wav            (OGG Vorbis or WAV)
    custom/audio/loops/<sound>.ogg or .wav          (engine and machinery loops)
  The file names match the template_ assets in the source repository
  (assets/graphics and assets/audio) without the "template_" prefix.
  Restart the game to apply changes. Invalid files are ignored (the game
  logs a warning and uses the built-in asset).

Controls: see docs/CONTROLS.md in the source repository, or press F1 in game.
