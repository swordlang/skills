# Skills for writing Sword

Instructions that let a coding agent write [Sword](https://swordlang.com)
programs that compile the first time. Sword looks enough like Go that an
agent guesses, and the guesses fail in the same few places: a type written
with a colon, a closure, a struct literal missing a field, two tasks writing
one slice. `sword/` collects those places, with programs that show the right
form.

It is for writing programs in Sword. Work on the compiler itself is outside
it.

## What is here

| | |
|---|---|
| `sword/SKILL.md` | the skill: what to write, and what is refused |
| `sword/reference/concurrency.md` | tasks, partitions, locks, channels, and what the race checker refuses |
| `sword/reference/std.md` | the standard library packages used most, with their calls |
| `sword/examples/` | programs that build and run, one subject each, and a package with tests |
| `sword/refused/` | the forms written first and refused, each with shield's message |
| `scripts/check.sh` | builds and runs all of it against a shield |

The skill is written for Sword 0.4.4.

## Installing

`sword/` is a directory in the [Agent Skills](https://agentskills.io) format:
a `SKILL.md` with a name and a description, and the files it points to.

For Claude Code, put it where skills are read, for yourself or for one
project:

```sh
git clone https://github.com/swordlang/skills
cp -r skills/sword ~/.claude/skills/sword          # every project
cp -r skills/sword your-project/.claude/skills/sword  # this project only
```

An agent that reads Agent Skills from another directory takes the same
`sword/` there. One that reads only an `AGENTS.md` at the root of your project
can be pointed at the skill with a line in it:

```markdown
Before writing Sword (.sword files), read skills/sword/SKILL.md.
```

## How it is checked

Every program in `sword/examples/` builds and does what its first line says,
and every file in `sword/refused/` is refused with the message it quotes. The
`check` workflow runs both on Linux and macOS, against the release the skill
names and against Sword's `develop` branch, on every change here and every
Monday, so that a change in the language shows up before it is released.

To run it yourself, with a shield built from the
[Sword repository](https://github.com/swordlang/sword):

```sh
SHIELD=/path/to/shield scripts/check.sh
```

## Contributing

A correction is welcome as an issue or a pull request. When the skill says
something about the language, an example or a refused form shows it, and
`scripts/check.sh` passes. Questions about the language itself go to the
[Sword repository](https://github.com/swordlang/sword).

## License

MIT, as Sword is.
