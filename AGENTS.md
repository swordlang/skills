# Working in this repository

This repository holds the `sword` skill, for writing programs in the Sword
language. To write Sword, read `sword/SKILL.md`; what follows is for changing
the skill.

## The rule

Nothing goes into the skill that has not been checked against the compiler. A
form the skill says works is used by a program in `sword/examples/`; a form it
says is refused has a file in `sword/refused/` whose first line is
`// refused: <part of the message>`. Then:

```sh
SHIELD=/path/to/shield scripts/check.sh
```

builds and runs every example, runs the tests of every package under
`sword/examples/`, and compiles every refused form. It must pass against the
release `SKILL.md` names.

An example starts with one of:

```sword
// expect: 6                    the exit status
// expect-output: sum: 285      a line the program prints, exit status 0
// build-only: why              built, not run (a server)
```

## Writing

- The skill is short on purpose and holds what an agent gets wrong. What the
  documentation at https://swordlang.com explains well, the skill links to.
- Each claim lives in one place: `SKILL.md` gives the rule, `reference/` the
  detail and the cases.
- Every code block is Sword that compiles, or a fragment of one of the
  examples.
- When Sword releases, the version in `SKILL.md`, `README.md`, the reference
  files and the workflow's matrix changes together, after the check passes
  against the new tag.
