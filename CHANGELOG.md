# Changelog

## 0.4 – 2026-12-09

- "On Hover" in the menu bar: the buddy can fade while the pointer is over it, and let clicks through to what is
  below once faded. Hold ⌥ to grab it.
- The buddy remembers its position on every display and goes back there when displays are connected or
  disconnected.
- "Check for Updates Daily" (off by default) and "Check Now" tell when a new version is out, with the `brew upgrade`
  command when Buddr was installed with Homebrew. Nothing is downloaded or installed.
- The menu bar list shows the version with its commit.
- Fixed: the buddy ran off the screen when windows of a disconnected display were moved over to the remaining one.

## 0.3 – 2026-11-19

- Agents in [Rex](https://www.superlogical.com/rex), as a third backend next to herdr and herdr-core: on this Mac and
  on the SSH hosts Rex.app is connected to.
- "Agents from" in the menu bar has a checkbox per backend (herdr, hc, rex), so any combination can be read.
- Two new buddies: a rattlesnake that swallows eggs while agents work, and a dino whose back plates light up like a
  progress bar.

## 0.2 – 2026-11-06

- New buddies next to the sheep: a corgi that digs while agents work, the Earth that spins with the Moon circling it,
  a rainbow cat flying on a pop-tart, and a UFO that beams up little sheep. They show the same signs as the sheep.
- Choose the buddy in the menu bar ("Buddy"), or let them take turns every 15, 30 or 60 minutes. A turn ends only
  while no agent needs you; the old buddy walks off the screen and the new one runs in.
- Install with Homebrew: `brew install --cask jsyrovy/tap/buddr`.

## 0.1 – 2026-11-05

The first release.

- A pixel-art sheep in a corner of the screen shows the state of all AI coding agents in
  [herdr](https://herdr.dev) and herdr-core (`hc`): busy while they work, jumping with a "!" when one waits for you,
  happy when one is done, dozing off when all are idle.
- Agents of local herdr sessions and its saved SSH machines, and of herdr-core on this Mac and the machines added to
  it.
- A name plate under the sheep names the agent that waits for you or is done.
- The menu bar item lists all agents by machine and workspace, and holds the settings: which backends to read, remote
  machines, animation, the name plate and hiding the sheep when nothing needs you.
- The sheep runs off the screen while a fullscreen app covers its display and comes back afterwards. Drag it anywhere
  (the position is remembered); click it to pet it.
- Requires macOS 14 or later and herdr or herdr-core.
