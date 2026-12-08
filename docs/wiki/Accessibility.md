# Accessibility

This page describes keyboard use, names exposed to assistive technology, and contrast in the published v0.1.0 window. The window title is Gaming PC Setup.

A full pass with NVDA or Narrator on a physical PC was not run for this wiki. What follows is what the source sets. Whether a given screen reader announces it is unverified here.

## Text size in v0.1.0

The window font is Segoe UI at 9 points. The log font is Consolas at 10 points. The title is Segoe UI at 20 points, bold. The percent label is 14 points, bold. The window scales with the font setting (`AutoScaleMode.Font`).

The client area starts at 890 by 624 pixels. The minimum window size is 760 by 580 pixels.

## Names a screen reader can use today

These accessible names are set in the published source:

| Control | Accessible name |
| --- | --- |
| Run mode list | Run mode |
| Setup log | Setup log |
| Progress bar | Setup progress |
| App list in Choose apps | Optional apps |

Buttons use their visible text as the name Windows Forms provides. The published source does not set a separate accessible name or description on each button. It does not call `AccessibilityNotifyClients` when status text changes. A screen reader may not be told automatically that the status line changed.

The status line is still visible text. Examples include "Waiting to start", "Running...", "Setup complete", and "Setup is still running. Keep this window open."

The progress control paints a bar and the window also shows a percent, such as `0%` or `100%`. The state is not indicated by color alone. The Run button text says Run, Running..., or Run again.

## Keyboard use today

The published source does not put an Alt-key shortcut in the button labels. There is no access key such as Alt+R.

The source does not assign a custom tab index and does not set access keys. A running-window tab pass was not done for this wiki, so the exact Tab sequence is unverified. The controls are created in this order: hardware summary, HWiNFO and CSV buttons, run-mode list, Windows tweaks, Preview changes, progress text, the log, then Run, Open report, Review drivers, Undo settings, Windows Update, and Game Controllers.

Labels are not tab stops by default. Buttons, the run-mode list, and the log are.

Choose apps uses a list with checkboxes. Windows tweaks uses a checked list with check-on-click. The published source does not document a key for those lists. The tweak dialog has **Save selection**. The app dialog has **Install selected** and **Cancel**. Install selected stays disabled until one app is checked. Escape is not set as a cancel key on the tweak dialog. Closing that dialog without Save selection keeps the previous tweak choices.

The window refuses to close while a run is active.

## Contrast today

The published window uses a dark blue background, light text, a teal progress line, and a yellow Run button. Those colors are in addition to the text labels above. There is no high contrast button. The source does not read the Windows high contrast flag.

## NVDA as a program

v0.1.0 does not list NVDA in the app picker. It does not install NVDA. You can use a screen reader you installed yourself. This program does not start it.

## Coming in the next release (PR #1)

[Pull request #1](https://github.com/BowieMoonenTTV/PC-Ready-Kit/pull/1) changes the window font and the information exposed to screen readers. The smoke test checks names, shortcuts, tab order, and the high contrast control. The pull request still asks for a hands-on pass with NVDA or Narrator, and for a look at the 12 point layout at your display scale, including Windows high contrast. Those live checks are unverified here.

### Text size

The window font is Segoe UI at 16 points, multiplied by the monitor DPI divided by 96, so the text follows Windows scaling. The log and the percent label use that same scale. The title is 10 points larger than the body. Text size switches the base among 16, 20, and 24 points, and the choice is remembered with the app checklist. The process turns on per-monitor DPI awareness before it creates a window. At 1600 pixels wide or more, the window uses two columns: summary and actions on the left, the full app checklist on the right. Below that, it is one scrolling column. Buttons have a minimum height of 36 pixels and grow with their text.

### Window name

The window accessible name is "PC Ready Kit". The accessible description is "Set up. Tune up. Game on. by COGI Industries. Gaming PC setup and repair for Windows." Those three lines are also visible in the header. The descriptive line is not conveyed by color.

### Status and progress

Status uses a live label. When the text changes, it notifies assistive technology of a name change. The status role is a status bar. Its description says screen readers are notified when it changes.

The progress control's role is a progress bar. Its value is the percent. The name includes the percent and the current message. The control notifies assistive technology when the percent crosses a new 10 point mark, starting at 10 percent.

The hardware summary, the mode detail, and the temperature line also update their accessible names when the text changes. The temperature line does not announce every two-second refresh. It announces when you connect a CSV log.

### Keyboard shortcuts

Button labels include an access key. The letter after the ampersand in the source is the Alt key.

| Control | Accessible name | Alt key |
| --- | --- | --- |
| Install or connect HWiNFO | Install or connect HWiNFO | Alt+H |
| Use CSV log | Use CSV log | Alt+V |
| Run mode label | Run mode | Alt+M |
| Windows tweaks | Windows tweaks | Alt+T |
| Preview changes | Preview changes | Alt+P |
| High contrast | High contrast | Alt+G |
| Standard colors, after you turn high contrast on | Standard colors | Alt+S |
| Run | Run | Alt+R |
| Run again | Run again | Alt+A |
| Open report | Open report | Alt+O |
| Review drivers | Review drivers | Alt+D |
| Undo settings | Undo settings | Alt+U |
| Windows Update | Windows Update | Alt+W |
| Game Controllers | Game Controllers | Alt+C |
| Grok Bot | Grok Bot | Alt+K |

While a run is active the Run button text is "Running..." and its accessible name is "Running". That label has no Alt key. The button is disabled during the run.

Tab indexes in the source put HWiNFO first, then CSV, the run-mode label, the run-mode list, tweaks, preview, high contrast, the progress bar, Run, Open report, Review drivers, Undo settings, Windows Update, Game Controllers, Grok Bot, and the log. The smoke test checks that the sensor button comes before the mode list, the mode list before the progress bar, the progress bar before Run, and Run before the log.

The app list description says every app starts unchecked and that NVDA is never installed unless you check it. The tweak list description says Space toggles the focused item. The driver list description says Space toggles the focused row, and that the row must be marked Ready for selection.

### High contrast

The **High contrast** button is in the run-mode row.

If Windows high contrast is already on, the window uses the system window, text, highlight, and control colors. Choosing the button does not replace those colors. The status line says "Windows high contrast is on. This window is using those colors."

If Windows high contrast is off, the button switches this window to a black background, white text, and yellow highlights. The status line says "High contrast colors on." The button then reads **Standard colors** (Alt+S). Choosing it again says "Standard colors on."

The window also listens for a Windows accessibility or color change and applies the theme again.

Borders are thicker while a contrast theme is on. Buttons keep their text labels, so the state is not indicated by color alone.

### NVDA the app

NVDA can be installed from Choose apps, and only if you check it. The WinGet id is `NVAccess.NVDA`. Full PC setup does not install it. No other mode installs it. The program does not start NVDA for you.
