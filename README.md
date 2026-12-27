# ansi

Colours and styles for text in the terminal. It is a package for
[Neuphoria](https://github.com/cklester/neuphoria).

```sh
neupkg add cklester/ansi
```

`neupkg` comes with Neuphoria from the first release after 1.0.0-alpha.2.

```euphoria
include ansi/ansi.e

puts(1, ansi:green("done") & "\n")
puts(1, ansi:style(" careful ", "bold white on red") & "\n")
puts(1, ansi:red("not " & ansi:bold("that") & " one") & "\n")
```

If the output goes to a file or another program, the text stays plain. So you can use
colours without checking anything.

| Function | What it does |
|---|---|
| `style(text, words)` | the text in a style, see below |
| `red` `green` `yellow` `blue` `magenta` `cyan` `gray` | short for one colour: `ansi:red("no")` |
| `bold` `dim` `italic` `underline` | short for one style |
| `strip(text)` | the text without colours and styles |
| `width(text)` | how many columns it takes: colours take none, and 中 takes two |
| `pad(text, columns, side)` | adds spaces up to that width; the text goes `'l'`eft, `'r'`ight or in the `'c'`entre |
| `enabled()` | 1 if text gets colours |
| `enable(yes)` | turns them on or off, whatever the output is |

The words of a style, with spaces between them:

- `bold`, `dim`, `italic`, `underline`, `inverse`, `strike`
- `black`, `red`, `green`, `yellow`, `blue`, `magenta`, `cyan`, `white`, `gray`, and
  `bright red` and so on
- `#ff8800`, any colour. Where the terminal has only 256 colours, it is the nearest one.
- `on` before a colour is for the background: `on yellow`, `on #202020`

A wrong word is an error. Not every terminal shows every style.

People who run your program can set `NO_COLOR=1` for no colours, or `FORCE_COLOR=1` to
have them in a file too.

On Windows it needs Windows 10 or later.

See it in use: [view_csv](https://github.com/cklester/view_csv) shows a CSV file as a table in the
terminal.

To run the tests: `neu tests/t_ansi.neu`

MIT licence.
