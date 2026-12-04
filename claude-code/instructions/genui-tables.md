## Genui tables → short cells only; long text goes in a list

In Paseo, a genui `Table` (a ```ui block or `render_ui`) sizes each column to
its longest cell and does not fit the card's width. A long cell pushes the
other columns past the right edge: the card shows only the first column, and
the rest sits behind a horizontal scroll the user has to find. (Owner,
2026-12-04: a two-column `Item | Note` table showed only the `Item` column.)

- Put only short cells in a `Table`: names, numbers, short SHAs, badges, a few
  words. No cell longer than about 30 characters, and at most 4 columns.
- When each item needs a sentence, use a list instead of a table: a `Text`
  with Markdown bullets (`- **Item:** what happened`), or `Steps`.
