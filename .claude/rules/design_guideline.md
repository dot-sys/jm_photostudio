---
paths:
  - "**/html/**"
  - "dev/**"
---

# Design Guideline (NUI)

Loading: path-scoped rule. Loads automatically when any file under `html/` or `dev/` is read or edited.
Applies to: every UI in RedMStuff. Reference implementations: `_template/html/css/style.css` (panel UI), `jm_inv/html/theme.css` (fullscreen skin).
Mood: a dark, worn 1899 ledger. Ink-black paper, cream serif text, one blood-red accent. Quiet, flat, no shine.

## Rules

- MUST copy the Tokens and Base blocks verbatim into the resource's `style.css` (skins: `theme.css`, in rem, see Fullscreen skin).
- MUST use only token colours. Allowed raw hex: the primary-button values below and `#1a1410`.
- MUST give every floating box the Panel frame.
- MUST keep `border-radius: 2px`. Use `50%` only for swatches and round icon buttons.
- MUST use exactly one `.btn-primary` per view. Put it left of `.btn-secondary`.
- MUST mark selected items with the Selected state (red wash + red border + 3px inset bar).
- NEVER use gold/brass, glow, `backdrop-filter`, `font-weight: bold` on headings, hover scale/lift, emoji icons, sans-serif, or pill shapes.
- NEVER use `jm_jewels/client/html/style.css` (legacy, unloaded).

## Tokens

```css
:root {
  --ink: rgba(14,11,9,.96); --ink-2: rgba(28,22,18,.72); --ink-3: rgba(8,6,5,.85);
  --paper: #e9dcc3; --paper-dim: #b3a284; --paper-faint: #7d6f5a;
  --rule: rgba(233,220,195,.16); --rule-strong: rgba(233,220,195,.32);
  --red: #a51d1d; --red-hi: #d23a2e; --red-wash: rgba(165,29,29,.18); --ok: #8fc98f;
  --serif: Georgia, "Times New Roman", serif; --display: "Times New Roman", Georgia, serif;
  --shadow: 0 18px 40px rgba(0,0,0,.75); --ease: cubic-bezier(.45,0,.25,1);
}
```

## Base

```css
* { box-sizing: border-box; margin: 0; padding: 0; user-select: none; }
html, body { height: 100%; overflow: hidden; background: transparent !important; }
body { font: 15px/1.5 var(--serif); color: var(--paper); }
button { font: inherit; color: inherit; }
:focus-visible { outline: 1px solid var(--red-hi); outline-offset: 2px; }
::-webkit-scrollbar { width: 5px; } ::-webkit-scrollbar-thumb { background: var(--red); }
```

## Panel frame

```css
.panel {
  background: radial-gradient(ellipse at top, rgba(120,30,20,.10), transparent 60%),
              linear-gradient(180deg, rgba(22,17,14,.96), var(--ink));
  border: 1px solid var(--rule-strong); border-top: 3px solid var(--red);
  outline: 1px solid var(--rule); outline-offset: -5px;
  border-radius: 2px; box-shadow: var(--shadow); padding: 18px 16px 14px;
}
.panel-header { text-align: center; padding-bottom: 10px; border-bottom: 1px solid var(--rule); position: relative; }
.panel-header::after { content: ""; position: absolute; left: 50%; bottom: -4px; width: 7px; height: 7px;
  background: var(--red); transform: translateX(-50%) rotate(45deg); }
.section { background: var(--ink-2); border: 1px solid var(--rule); border-radius: 2px; padding: 9px 12px; }
.section-header { display: flex; justify-content: space-between; align-items: baseline;
  margin-bottom: 6px; padding-bottom: 5px; border-bottom: 1px dotted var(--rule); }
.panel-footer { padding-top: 10px; border-top: 1px solid var(--rule); }
```

## Typography

```css
h1, h2, h3 { font-family: var(--display); font-weight: normal; text-transform: uppercase;
  text-shadow: 0 2px 6px rgba(0,0,0,.9); }
h1 { font-size: 24px; letter-spacing: 5px; }
h2 { font-size: 17px; letter-spacing: 3px; }
h3 { font-size: 13px; letter-spacing: 2.5px; color: var(--paper-dim); }
.subtitle { font-size: 12px; font-style: italic; letter-spacing: 1px; color: var(--paper-dim); }
.current-label { font-size: 13px; font-style: italic; }
.hint { font-size: 11px; font-style: italic; color: var(--paper-faint); }
```

## Buttons

```css
.btn-primary, .btn-secondary { min-height: 40px; padding: 8px 16px; border-radius: 2px; cursor: pointer;
  font-size: 13px; letter-spacing: 2px; text-transform: uppercase;
  transition: background .15s, border-color .15s, color .15s; }
.btn-primary { background: linear-gradient(180deg,#b52424,#7a1414); color: #f6ecd9; border: 1px solid #d9493b;
  box-shadow: inset 0 0 0 1px rgba(0,0,0,.45), 0 4px 12px rgba(0,0,0,.55); text-shadow: 0 1px 2px rgba(0,0,0,.7); }
.btn-primary:hover { background: linear-gradient(180deg,#c92d2d,#8c1818); }
.btn-primary:active { background: #6e1212; }
.btn-secondary { background: rgba(10,8,6,.6); color: var(--paper-dim); border: 1px solid var(--rule-strong); }
.btn-secondary:hover { color: var(--paper); border-color: var(--red); background: var(--red-wash); }
.icon-btn { width: 40px; height: 40px; }
.icon-btn svg { width: 20px; fill: none; stroke: currentColor; stroke-width: 1.8; }
button:disabled { opacity: .4; cursor: default; }
```

`.icon-btn` also takes the `.btn-secondary` style.

## Selected state (chips, rows, cards, tabs)

```css
.chip { background: rgba(10,8,6,.55); border: 1px solid var(--rule); border-radius: 2px;
  color: var(--paper-dim); padding: 6px 8px; font-size: 12px; }
.chip:hover { border-color: var(--rule-strong); color: var(--paper); }
.chip.active { background: var(--red-wash); border-color: var(--red); color: var(--paper);
  box-shadow: inset 3px 0 0 var(--red-hi); }
.tab { background: none; border: 0; border-bottom: 2px solid transparent; color: var(--paper-faint);
  font-size: 13px; letter-spacing: 2px; text-transform: uppercase; padding: 7px 12px; }
.tab.active { color: var(--paper); border-bottom-color: var(--red-hi); }
.swatch { width: 30px; height: 30px; border-radius: 50%; box-shadow: 0 0 0 2px #1a1410, 0 0 0 3px var(--rule); }
.swatch:hover { box-shadow: 0 0 0 2px #1a1410, 0 0 0 3px var(--paper-dim); }
.swatch.active { box-shadow: 0 0 0 2px #1a1410, 0 0 0 4px var(--red-hi); }
```

## Inputs and errors

```css
input { width: 100%; padding: 7px 10px; background: rgba(5,4,3,.7); border: 0;
  border-bottom: 1px solid var(--rule-strong); border-radius: 0; color: var(--paper);
  font: italic 13px var(--serif); outline: none; user-select: text; }
input:focus { border-bottom-color: var(--red-hi); background: rgba(5,4,3,.9); }
input::placeholder { color: var(--paper-faint); }
input[type=range] { accent-color: var(--red-hi); }
.error { color: var(--red-hi); font-size: 11px; padding-left: 8px; border-left: 2px solid var(--red); }
```

## Toast and key badge

```css
.toast { background: var(--ink-3); border: 1px solid var(--rule-strong); border-left: 3px solid var(--red);
  padding: 8px 16px; font-size: 13px; letter-spacing: 1px; box-shadow: 0 6px 16px rgba(0,0,0,.6); }
.key-prompt { background: var(--ink); border: 1px solid var(--rule-strong); border-bottom: 2px solid var(--red);
  border-radius: 2px; padding: 4px 9px; font-size: 15px; font-weight: bold; }
```

## Layout and motion

| Item | Value |
|---|---|
| Spacing scale | 4 / 6 / 8 / 10 / 12 / 16 / 18 px |
| Side panel | 440px wide, 40px from screen edge, `max-height: 94vh` |
| Borders | top keyline `3px --red`; outer `1px --rule-strong`; dividers `1px --rule`; inside sections `1px dotted --rule` |
| Transitions | `.15s`; inputs `.2s`; layers `.2–.3s var(--ease)` |
| Enter animation | fade + `translateY(10px)` |

## Feel (interaction)

| Moment | Behaviour |
|---|---|
| Open | Panel fades in with the enter animation. Focus lands on `.btn-secondary` (or the search input when the view has one). |
| Close | Escape always closes, plus a visible close/cancel button. UI hides first, then posts `close`. |
| Selecting | Click selects (Selected state) and shows its name in `.current-label`. `.btn-primary` stays disabled until a valid choice exists. |
| Confirm | One click on `.btn-primary`. No confirm dialogs, except for deleting player-made things. |
| Result | Server outcome: `Core.NotifyRightTip`, 4000 ms. UI-only feedback: `.toast`, about 2200 ms. Errors inline with `.error`. |
| Empty | Empty grids show empty slots or one `.hint` line, never a blank panel. |
| Hover | Colour and border change only, `.15s`. Tooltips use the host or `.section` style, never the browser `title`. |
| Keyboard | Enter confirms in inputs. Tab order follows reading order. Never swallow game keys outside an input. |

## Icons

- Inline SVG only, `viewBox="0 0 24 24"`, `fill: none; stroke: currentColor; stroke-width: 1.8`, line caps round.
- One concept per icon, drawn like an engraving: outlines, no fills, no colour of their own.
- Item art comes from the inventory's own `.png` images. Never redraw item art.

## Voice (German text)

- Address the player with `du`. Short, plain, period-flavoured where it fits (`Handwerk seit 1899`), never modern slang.
- Buttons: one verb in infinitive (`Kaufen`, `Ablegen`, `Schließen`). Uppercase comes from CSS, never from the locale string.
- Notifies: one full sentence with a period (`Du kannst nicht mehr tragen.`).
- Hints: what to do next, in one line (`Schmuck aus dem Inventar hierher ziehen`).
- Umlauts as real characters (`ä ö ü ß`), files saved as UTF-8 with `<meta charset="utf-8">`.

## Fullscreen skin

Skins that cover the whole screen (`jm_inv`) scale with the screen height instead of using px.

```css
html { font-size: calc(100vh / 67.5); }
```

- 1rem = 16px at 1080p. Every px value above converts as `px / 16` rem (`18px` = `1.125rem`, `3px` keyline = `.1875rem`).
- Hairlines use `--line: .0625rem`.
- Layout: full-width top bar (`--bar`, red keyline on top), dark side columns that fade out (`--shade`, `--fade`), centre kept clear for the character.
- Override host classes in place. Never add a second visual language next to the host's leftovers: restyle or hide them.
- Every skin change MUST look right in `dev/` preview, both `preview.html` (two inventories) and `preview-main.html` (one).
