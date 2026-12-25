/// The soft sounds of the room. The files are Resources/sound_<name>.wav, made by scripts/generate_sounds.py.
enum SoundEffect: String, CaseIterable {
    case pin        // a note is pinned on the board
    case tick       // something is ticked off
    case rustle     // paper goes to the Trash
    case chime      // the focus timer is done
    case bell       // the bell at the kitten's house
    case meow
}
